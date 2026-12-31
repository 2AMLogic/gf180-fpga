"""The committed item7-stepb record, its gate and its input checks (issue #400).

    python3 -I -m unittest discover -s measurements/item7-stepb

Standard library only: no PDK, klt or simulator.
"""

import copy
import gzip
import importlib.util
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("item7_stepb_replay", HERE / "replay.py")
replay = importlib.util.module_from_spec(spec)
spec.loader.exec_module(replay)
gate = replay.gate


class GateTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.paths = []
        for name in (gate.DEF, gate.NETLIST, gate.SPEF, gate.REPORT):
            dest = Path(tmp.name) / Path(name).name
            shutil.copyfile(ROOT / name, dest)
            self.paths.append(dest)
        self.def_path, self.netlist, self.spef, self.report = self.paths

    def edit_annotation(self, **values):
        report = json.loads(self.report.read_text())
        report["corners"][0]["spef_annotation"].update(values)
        self.report.write_text(json.dumps(report))

    def assert_fails(self, text):
        record = gate.check(*self.paths)
        self.assertFalse(record["passed"])
        self.assertIn(text, "\n".join(record["failures"]))

    def test_committed_pair_passes_while_the_strict_checker_fails(self):
        record = gate.check(*self.paths)
        self.assertEqual(record["failures"], [])
        self.assertEqual(record["strict_checker"]["exit"], 1)
        self.assertEqual(record["spef_nets_with_cap"], 504)

    def test_missing_net(self):
        text = self.spef.read_text()
        start = text.index("*D_NET")
        end = text.index("*END", start) + len("*END")
        self.spef.write_text(text[:start] + text[end:])
        self.assert_fails("have no *D_NET block")

    def test_reader_warning(self):
        self.edit_annotation(reader_warning_count=1)
        self.assert_fails("reader_warning_count")

    def test_partial_driver(self):
        self.edit_annotation(partially_unannotated_driver_count=1)
        self.assert_fails("partially_unannotated_driver_count")

    def test_additional_unannotated_driver(self):
        self.edit_annotation(
            unannotated_driver_count=8, unannotated_driver_sample=["_08_/Q"]
        )
        self.assert_fails("additional unannotated driver")

    def test_accepted_output_with_a_net(self):
        text = self.def_path.read_text()
        self.def_path.write_text(
            text.replace("( clkload0 I )", "( clkload0 I ) ( clkload0 ZN )", 1)
        )
        self.assert_fails("clkload0/ZN: a DEF net connects it")

    def test_accepted_output_on_a_special_net(self):
        original = self.def_path.read_text()
        report = json.loads(self.report.read_text())
        for connection in ("( clkload0 ZN )", "( * ZN )"):
            with self.subTest(connection):
                head, mark, tail = original.partition("\nSPECIALNETS ")
                text = head + mark + tail.replace("( * VDD )", "( * VDD ) " + connection, 1)
                self.assertNotEqual(text, original)
                self.def_path.write_text(text)
                # Keep the report consistent with the edited DEF.
                report["def_content_hash"] = gate.checker.sha256_file(self.def_path)
                self.report.write_text(json.dumps(report))
                self.assert_fails("clkload0/ZN: a DEF net connects it")


class WrapperTest(unittest.TestCase):
    def test_missing_reference_is_a_replay_error(self):
        with tempfile.TemporaryDirectory() as tmp:
            here = Path(tmp) / "measurements/item7-stepb"
            here.mkdir(parents=True)
            shutil.copyfile(HERE / "run.sh", here / "run.sh")
            subprocess.run(["git", "init", "-q", tmp], check=True)
            out = Path(tmp) / "out"
            proc = subprocess.run(
                ["bash", str(here / "run.sh"), str(out)],
                capture_output=True, text=True, check=False,
            )
            self.assertEqual(proc.returncode, 2, proc.stderr)
            self.assertIn("run.json is missing or unreadable", proc.stderr)
            self.assertFalse(out.exists())


class InputTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.listing = "measurements/item7-stepb/inputs.sha256"
        names = [line.split()[1] for line in (ROOT / self.listing).read_text().splitlines()]
        for name in [self.listing, *names]:
            (self.root / name).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / name, self.root / name)

    def test_committed_inputs_verify(self):
        replay.verify(self.root)

    def test_modified_input(self):
        with (self.root / gate.SPEF).open("a") as stream:
            stream.write("\n")
        with self.assertRaisesRegex(replay.ReplayError, "modified"):
            replay.verify(self.root)

    def test_modified_sdf(self):
        (path,) = (self.root / "measurements/item7-stepb").glob("*.sdf.gz")
        path.write_bytes(gzip.compress(gzip.decompress(path.read_bytes()) + b"\n"))
        with self.assertRaisesRegex(replay.ReplayError, "modified"):
            replay.verify(self.root)
        # The report's hash still catches it if inputs.sha256 is re-stamped.
        with self.assertRaisesRegex(replay.ReplayError, "content_hash"):
            replay.sdf_bytes(self.root)


class RecordTest(unittest.TestCase):
    def setUp(self):
        self.record = json.loads((HERE / "run.json").read_text())

    def test_covers_the_step_b_ids_with_all_three_legs(self):
        ids = [r["id"] for r in json.loads((ROOT / replay.RECORD).read_text())["runs"]]
        self.assertEqual([c["id"] for c in self.record["cases"]], ids)
        for case in self.record["cases"]:
            self.assertEqual(case["control"]["result"], "pass", case["id"])
            self.assertRegex(case["negative_control"]["bench_verdict"], replay.BEHAVIORAL)
            report = json.loads((HERE / case["timed"]["report"]).read_text())
            self.assertEqual(report["environment"]["sdf"]["file"]["sha256"],
                             self.record["sdf_sha256"])

    def test_compare_names_a_changed_verdict(self):
        other = copy.deepcopy(self.record)
        self.assertEqual(replay.differences(self.record, other), [])
        other["cases"][0]["timed"]["result"] = "pass"
        self.assertEqual(replay.differences(self.record, other), [other["cases"][0]["id"]])

    def test_compare_rejects_duplicate_and_missing_ids(self):
        duplicated = copy.deepcopy(self.record)
        extra = copy.deepcopy(duplicated["cases"][0])
        extra["timed"]["result"] = "pass"
        duplicated["cases"].insert(0, extra)
        short = copy.deepcopy(self.record)
        del short["cases"][0]
        swapped = copy.deepcopy(self.record)
        swapped["cases"][0] = swapped["cases"][1]
        for bad in (duplicated, short, swapped):
            for pair in ((bad, self.record), (self.record, bad), (bad, bad)):
                with self.assertRaisesRegex(replay.ReplayError, "IDs"):
                    replay.differences(*pair)


if __name__ == "__main__":
    unittest.main()
