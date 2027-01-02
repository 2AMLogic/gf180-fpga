"""tb_logic_tile_bitstream_timed.v against the shared bench it copies (issue #407).

    python3 -I -m unittest discover -s verification/stepb

Needs Icarus; no PDK. RTL only, zero delay.
"""

import re
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SHARED = "verification/stepa/tb_logic_tile_2stage_bitstream.v"
TIMED = "verification/stepb/tb_logic_tile_bitstream_timed.v"
STAMP = "verification/common/bitstream"
MATRIX = "rtl/common/rtl/logic_tile_switch_matrix.v"
TILES = {
    3: ("-DSTEPB_TILE", "rtl/stepb/logic_tile_routed_3stage.v", "rtl/stepb/lut4_middle.v",
        "rtl/stepb/lut4_output.v"),
    2: ("-DSTEPA_TILE", "rtl/stepa/logic_tile_routed_2stage.v", "rtl/stepa/lut4_slice_reg.v"),
}
# One case per stimulus task; comb and regbel also run the mutation loop: run_comb, run_reg, run_corpus_comb, run_regcasc, run_regbel.
CASES = {
    "comb": "top_io",
    "reg": "top_reg",
    "casc2": "corpus/casc2_s1",
    "regcasc": "corpus/regcasc_s1",
    "regbel": "corpus/regbel_a_s1",
}
MUTATED = ("comb", "regbel")
STA_20NS = ("+clk_half_ns=10", "+launch_ns=0.1", "+sample_ns=0.1")


def top(stages):
    return f"tb_logic_tile_{stages}stage_bitstream"


class TimedBench(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = Path(tmp.name)

    def build(self, bench, stages=3, signals=None):
        define, *sources = TILES[stages]
        sim = self.tmp / f"{Path(bench).stem}-{stages}.vvp"
        command = ["iverilog", "-g2012", define, "-s", top(stages), "-o", str(sim)]
        files = [bench, MATRIX, *sources]
        if signals:
            dump = self.tmp / "dump.v"
            names = ", ".join(f"{top(stages)}.{s}" for s in signals)
            dump.write_text(
                "module dump; initial begin "
                f'$dumpfile("{sim}.vcd"); $dumpvars(0, {names}); end endmodule\n'
            )
            command += ["-s", "dump"]
            files.append(str(dump))
        subprocess.run([*command, *files], cwd=ROOT, check=True)
        return sim

    def simulate(self, sim, design, *extra):
        stem = CASES[design]
        if design in MUTATED:
            extra = ("+mutate", *extra)
        return subprocess.run(
            ["vvp", "-n", str(sim), f"+bin={STAMP}/{stem}.bin",
             f"+map={STAMP}/logic4_configmem.map", f"+wiring={STAMP}/{stem}.wiring",
             f"+design={design}", *extra],
            cwd=ROOT, check=True, text=True, capture_output=True,
        ).stdout.splitlines()

    def test_defaults_reproduce_the_shared_bench(self):
        """Same transcript and the same waveform on every DUT port."""
        ports = ("clk", "cfg", "tin", "tout")
        for stages in TILES:
            sims = [self.build(b, stages, ports) for b in (SHARED, TIMED)]
            for design in CASES:
                with self.subTest(stages=stages, design=design):
                    logs, waves = [], []
                    for sim in sims:
                        log = self.simulate(sim, design)
                        # The $finish line names the source file and line.
                        logs.append([re.sub(r"^\S+:\d+: ", "", s) for s in log
                                     if not s.startswith(("TIMING:", "VCD "))])
                        text = Path(f"{sim}.vcd").read_text()
                        waves.append(text[text.index("$version"):])
                    self.assertTrue(any(s.startswith("PASS:") for s in logs[0]))
                    self.assertEqual(logs[0], logs[1])
                    self.assertEqual(waves[0], waves[1])

    def test_20ns_mode_times_every_edge_launch_and_sample(self):
        """Read the VCD, not the bench's own TIMING lines."""
        sim = self.build(TIMED, signals=("clk", "pad_in", "unused", "cfg", "flush", "checks"))
        for design in CASES:
            with self.subTest(design=design):
                log = self.simulate(sim, design, *STA_20NS)
                self.assertTrue(any(s.startswith("PASS:") for s in log), log[-3:])
                edges, changes = self.read_vcd(Path(f"{sim}.vcd"))
                gaps = {b - a for a, b in zip(edges, edges[1:])}
                self.assertEqual(gaps, {20000})
                self.assertEqual(edges[0], 19900)       # the first vector's lead
                offsets = {"pad_in": 100, "unused": 100, "flush": 100, "checks": 19900}
                if design in MUTATED:       # otherwise cfg changes only at time 0
                    offsets["cfg"] = 100
                for name, offset in offsets.items():
                    times = [t for t in changes[name] if t > 0]
                    self.assertTrue(times, name)
                    self.assertGreaterEqual(min(times), edges[0], name)
                    self.assertEqual({(t - edges[0]) % 20000 for t in times}, {offset}, name)

    @staticmethod
    def read_vcd(path):
        names, edges, changes, now = {}, [], {}, 0
        for line in path.read_text().splitlines():
            if line.startswith("$var"):
                word = line.split()
                names[word[3]] = word[4]
            elif line.startswith("#"):
                now = int(line[1:])
            elif line and line[0] in "01xzb" and not line.startswith("$"):
                value, code = line.split() if line[0] == "b" else (line[0], line[1:])
                name = names[code]
                if name == "clk" and value == "1":
                    edges.append(now)
                changes.setdefault(name, []).append(now)
        return edges, changes

    def timing(self, design, *extra):
        log = self.simulate(self.build(TIMED), design, *extra)
        return {s.split()[1]: s for s in log if s.startswith("TIMING:")}

    def test_stretching_the_clock_alone_keeps_the_1ns_lead(self):
        timing = self.timing("regbel", "+clk_half_ns=10")
        self.assertIn("gap=20.000..22.000", timing["edges"])
        for name in ("data", "enable", "reset"):
            self.assertIn("before=1.000..1.000", timing[name])

    def test_monitor_covers_data_enable_and_reset(self):
        timing = self.timing("regbel", *STA_20NS)
        self.assertIn("gap=20.000..20.000", timing["edges"])
        for name in ("data", "enable", "reset", "unused", "cfg", "flush"):
            self.assertIn("after=0.100..0.100 before=19.900..19.900", timing[name])
        self.assertIn("after=19.900..19.900 before=0.100..0.100", timing["sample"])

    def test_bad_settings_are_rejected(self):
        sim = self.build(TIMED)
        for extra in (("+launch_ns=0", "+sample_ns=0.1"), ("+launch_ns=5", "+sample_ns=0.1"),
                      ("+launch_ns=0.1",), ("+sample_ns=0.1",), ("+clk_half_ns=0",)):
            with self.subTest(extra):
                log = self.simulate(sim, "comb", *extra)
                self.assertTrue(any("FAIL" in s and "bad +clk_half_ns" in s for s in log))
                self.assertFalse(any(s.startswith("PASS:") for s in log))


if __name__ == "__main__":
    unittest.main()
