"""Trace two failing vectors of a finished replay and compare them with STA.

    source flow/pdk-root.sh && pdk_init
    python3 -I measurements/item7-stepb-20ns/localize.py REPLAY_OUTPUT OUT.json

REPLAY_OUTPUT is a finished `run.sh` directory. The timed leg is rebuilt from
klt's own annotated inputs with a VCD dump, must reproduce the replay's baseline
line, and the arrival at each pin of PATHS is read from the VCD. paths.tcl
reports the same paths with the STA request's ideal clock and with the clock
network propagated. Every timed leg is also rerun without +mutate to count its
baseline mismatches by check. Times are ns after the launching rising edge of `clk`.
"""

import collections
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
LIBRARY = "gf180mcu_fd_sc_mcu9t5v0"
TOP = "tb_logic_tile_3stage_bitstream"
DUT = "logic_tile_routed_3stage"

# case -> launching edge and the pins of the failing path, in order. The
# launching edge is the third rising edge after the vector was launched
# (BEL output register) in both cases.
PATHS = {
    "stepb_quad4_s1": {
        "check": "y = a^b^c^d",
        "vector": "{f,e,d,c,b,a} = 000011",
        "launch_edge_ns": 399.9,
        "pins": ["clkbuf_0_clk/Z", "clkbuf_3_0__f_clk/Z", "g_slice[3].u_output/_8_/Q",
                 "u_sm/place3/Z", "u_sm/_185_/Z", "u_sm/_188_/ZN", "u_sm/_191_/ZN"],
        "capture": "s_out[2], sampled 19.9 ns after the edge",
        "sta": ["output"],
    },
    "stepb_casc2_s1": {
        "check": "y = ((a^b^c^d)&e)^f",
        "vector": "{f,e,d,c,b,a} = 010001",
        "launch_edge_ns": 2599.9,
        "pins": ["g_slice[2].u_output/_8_/CLK", "g_slice[2].u_output/_8_/Q",
                 "u_sm/rebuffer4/Z", "u_sm/_213_/Z", "u_sm/_214_/ZN", "u_sm/_215_/ZN",
                 "u_sm/_234_/I1", "u_sm/_234_/Z", "_02_/D"],
        "capture": "_02_/D, captured by _02_/CLK of the next edge",
        "capture_clock": "_02_/CLK",
        "sta": ["loop_out", "loop_in"],
    },
}


def vcd_changes(path, renamed):
    """{"instance/pin": [(time in ns, value), ...]} for the DUT's cell pins.

    `renamed` maps the instance names klt changed back to the netlist's.
    """
    scope, names, changes, now = [], {}, {}, 0.0
    with open(path) as stream:
        for line in stream:
            word = line.split()
            if not word:
                continue
            if word[0] == "$scope":
                scope.append(word[2])
            elif word[0] == "$upscope":
                scope.pop()
            elif word[0] == "$var" and len(scope) == 3:      # bench, dut, cell
                names.setdefault(word[3], []).append(f"{renamed.get(scope[2], scope[2])}/{word[4]}")
            elif line[0] == "#":
                now = int(line[1:]) / 1000
            elif line[0] in "01xz":
                for name in names.get(line[1:].strip(), ()):
                    changes.setdefault(name, []).append((now, line[0]))
    return changes


def first_change(changes, pin, after):
    return next(round(t - after, 3) for t, _ in changes[pin] if t > after)


def trace(replay, case, spec, models, tmp):
    leg = replay / "work" / case / "timed"
    request = json.loads((leg / "request.json").read_text())
    (netlist,) = leg.glob("klt_sdf_renamed_sources/*/*.v")
    dump, vcd, sim = tmp / "dump.v", tmp / f"{case}.vcd", tmp / f"{case}.vvp"
    dump.write_text(
        f'module dump; initial begin $dumpfile("{vcd}"); $dumpvars(0, {TOP}.dut);\n'
        f"#{spec['launch_edge_ns'] + 81} $dumpoff; end endmodule\n"
    )
    sources = [request["sources"][0], *models, netlist, leg / "klt_sdf_annotate.v", dump]
    subprocess.run(
        ["iverilog", "-g2012", "-gspecify", "-ginterconnect", "-Ttyp", "-DSTEPB_TILE=1",
         "-s", TOP, "-s", "klt_sdf_annotate", "-s", "dump", "-o", sim, *sources],
        check=True, stderr=subprocess.DEVNULL,
    )
    plusargs = [a for a in request["testbench"]["plusargs"] if a != "+mutate"]
    log = subprocess.run(
        ["vvp", "-n", sim, *plusargs, "+verbose"],
        check=True, text=True, capture_output=True, cwd=ROOT,
    ).stdout.splitlines()
    record = json.loads((replay / "run.json").read_text())
    want = next(c for c in record["cases"] if c["id"] == case)["timed"]["baseline"]
    if want not in log:
        raise ValueError(f"{case}: the rebuilt leg does not reproduce {want!r}")
    first = next(s.strip() for s in log if "mismatch:" in s)
    if spec["check"] not in first:
        raise ValueError(f"{case}: first mismatch is {first!r}")
    sdf = json.loads((leg / "report.json").read_text())["environment"]["sdf"]
    renamed = {r["to"]: r["from"] for r in sdf["renamed"]}
    changes, edge = vcd_changes(vcd, renamed), spec["launch_edge_ns"]
    result = {k: spec[k] for k in ("vector", "launch_edge_ns", "capture")} | {
        "first_mismatch": first,
        "baseline": want,
        "simulated_arrival_ns": {p: first_change(changes, p, edge) for p in spec["pins"]},
    }
    if "capture_clock" in spec:
        arrival = first_change(changes, spec["capture_clock"], edge + 20) + 20
        result["simulated_capture_clock_ns"] = round(arrival, 3)
    return result


def mismatches(replay, case):
    """Baseline mismatches by check, from klt's own compiled timed leg."""
    leg = replay / "work" / case["id"] / "timed"
    plusargs = json.loads((leg / "request.json").read_text())["testbench"]["plusargs"]
    log = subprocess.run(
        ["vvp", "-n", "sim.vvp", *[a for a in plusargs if a != "+mutate"], "+verbose"],
        check=True, text=True, capture_output=True, cwd=leg / "sim_build_icarus",
    ).stdout
    if case["timed"]["baseline"] not in log.splitlines():
        raise ValueError(f"{case['id']}: the rerun does not reproduce the baseline")
    return dict(sorted(collections.Counter(
        re.findall(r"^  mismatch: (.*) @\d+$", log, re.M)
    ).items()))


def sta_paths(mode, lib, tmp):
    script = tmp / f"{mode}.tcl"
    script.write_text(
        f"set lib {lib}\nset clock_mode {mode}\n" + (HERE / "paths.tcl").read_text()
    )
    text = subprocess.run(
        ["openroad", "-no_init", "-exit", script],
        check=True, text=True, capture_output=True, cwd=ROOT,
    ).stdout
    found = {}
    for name, body in re.findall(r"^PATH (\w+)\n(.*?)^ENDPATH", text, re.M | re.S):
        if name == "all_outputs":
            slack = re.findall(r"^(\S+) \(output\)\s+\S+\s+\S+\s+(-?[\d.]+) \(", body, re.M)
            found[name] = {port: float(x) for port, x in slack}
            continue
        arrivals = re.findall(r"^\s+-?[\d.]+\s+([\d.]+) [v^] (\S+) \(", body, re.M)
        found[name] = {
            "arrival_ns": {pin: float(t) for t, pin in arrivals},
            "slack_ns": float(re.search(r"(-?[\d.]+)\s+slack", body)[1]),
        }
    return found


def main(argv):
    replay, output = Path(argv[0]).resolve(), Path(argv[1])
    lib = Path(os.environ["PDK_ROOT"]) / os.environ["PDK"] / "libs.ref" / LIBRARY
    models = [lib / "verilog/primitives.v", lib / f"verilog/{LIBRARY}.v"]
    cases = json.loads((replay / "run.json").read_text())["cases"]
    with tempfile.TemporaryDirectory() as scratch:
        tmp = Path(scratch)
        result = {
            "simulated": {c: trace(replay, c, s, models, tmp) for c, s in PATHS.items()},
            "baseline_mismatches": {c["id"]: mismatches(replay, c) for c in cases},
            "sta": {m: sta_paths(m, lib, tmp) for m in ("ideal", "propagated")},
        }
    output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main(sys.argv[1:])
