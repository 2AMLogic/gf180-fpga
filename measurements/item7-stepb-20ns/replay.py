"""Run the Step B table with the stimulus timing STA graded (issue #407).

    python3 -I replay.py verify
    python3 -I replay.py run KLT NEW_OUTPUT_DIRECTORY
    python3 -I replay.py compare RECORDED_RUN_JSON REPLAYED_RUN_JSON

Use run.sh. Cases, legs, SDF, annotation gate and verdict rules are
../item7-stepb/replay.py, unchanged. This experiment replaces the bench and adds
the timing plusargs of request.json to every leg, then requires the bench's
measured edge, launch and sample times to equal the request's.

Exit 0: every timed case passes with complete annotation. Exit 3: the controls
behaved and at least one timed case failed or passed with incomplete annotation.
Exit 2: replay error.
"""

import importlib.util
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location(
    "item7_stepb_replay", HERE.parent / "item7-stepb" / "replay.py"
)
base = importlib.util.module_from_spec(spec)
spec.loader.exec_module(base)
ReplayError = base.ReplayError
base_verify, base_simulate = base.verify, base.simulate
base_comparable = base.comparable

LISTING = "measurements/item7-stepb-20ns/inputs.sha256"
REQUEST = json.loads((HERE / "request.json").read_text())
INPUT_CLASSES = ("data", "enable", "reset", "unused", "cfg", "flush")
TIMING = re.compile(
    r"^TIMING: (\w+) n=(\d+)((?: (?:gap|after|before)=-?[0-9.]+\.\.-?[0-9.]+)+)$"
)


def verify(root=ROOT):
    """Check #400's inputs, this experiment's inputs and the clock period."""
    sdf = base_verify(root)
    for line in (root / LISTING).read_text().splitlines():
        want, name = line.split(maxsplit=1)
        path = root / name
        if not path.is_file() or base.sha256(path.read_bytes()) != "sha256:" + want:
            raise ReplayError(f"{LISTING}: {name} is missing or modified")
    sta = json.loads((root / REQUEST["sta_request"]).read_text())
    period = sta["constraints"]["clock_period_ns"]
    if period != REQUEST["expected_timing_ns"]["edge_gap"]:
        raise ReplayError(f"the STA period is {period} ns, not the requested edge gap")
    return sdf


def measured_timing(lines, registered):
    """Parse the bench's TIMING lines and require the requested times."""
    want = REQUEST["expected_timing_ns"]
    found = {}
    for line in lines:
        if not line.startswith("TIMING:"):
            continue
        match = TIMING.match(line)
        if not match or match[1] in found:
            raise ReplayError(f"unexpected timing line: {line}")
        ranges = dict(item.split("=") for item in match[3].split())
        found[match[1]] = {"n": int(match[2])} | {
            k: [float(x) for x in v.split("..")] for k, v in ranges.items()
        }
    expected = {"edges": {"gap": [want["edge_gap"]] * 2}}
    for name in INPUT_CLASSES:
        expected[name] = {"before": [want["launch_before_capture"]] * 2}
        # A combinational design's enable and reset pads change only at time 0.
        if registered or name not in ("enable", "reset"):
            expected[name]["after"] = [want["launch_after_edge"]] * 2
    expected["sample"] = {
        "after": [want["sample_after_edge"]] * 2,
        "before": [want["sample_before_next_edge"]] * 2,
    }
    got = {k: {r: x for r, x in v.items() if r != "n"} for k, v in found.items()}
    if got != expected or any(v["n"] < 1 for v in found.values()):
        raise ReplayError(f"measured stimulus timing {found} is not {expected}")
    return found


def simulate(klt, out, case, leg, sources, sdf=None):
    retimed = case | {
        "bench": REQUEST["bench"],
        "plusargs": [*case["plusargs"], *REQUEST["timing_plusargs"]],
    }
    result, renamed = base_simulate(klt, out, retimed, leg, sources, sdf)
    log = out / "work" / case["id"] / leg / "test_icarus.log"
    try:
        result["timing"] = measured_timing(
            log.read_text(errors="replace").splitlines(),
            any(f"+design={d}" in case["plusargs"] for d in ("reg", "regcasc", "regbel")),
        )
    except ReplayError as error:
        raise ReplayError(f"{case['id']} {leg}: {error}") from None
    return result, renamed


def comparable(record):
    keys = ("request", "bench_sha256")
    return base_comparable(record) | {k: record.get(k) for k in keys}


base.verify, base.simulate, base.comparable = verify, simulate, comparable


def run(klt, out):
    rc = base.run(klt, out)
    path = out / "run.json"
    record = {
        "request": REQUEST,
        "bench_sha256": base.sha256((ROOT / REQUEST["bench"]).read_bytes()),
    } | json.loads(path.read_text())
    base.item7.write_json(path, record)
    return rc


def main(argv):
    try:
        if argv == ["verify"]:
            verify()
            print("item7-stepb-20ns: inputs and archived SDF verified")
            return 0
        if len(argv) == 3 and argv[0] == "run":
            return run(argv[1], Path(argv[2]).resolve())
        if len(argv) == 3 and argv[0] == "compare":
            recorded, replayed = (json.loads(Path(p).read_text()) for p in argv[1:])
            changed = base.differences(recorded, replayed)
            if changed:
                raise ReplayError(f"the replay differs from the record: {changed}")
            print("item7-stepb-20ns: verdicts, timing and annotation match the record")
            return 0
    except (ReplayError, OSError, ValueError, KeyError) as error:
        print(f"item7-stepb-20ns: replay error: {error}", file=sys.stderr)
        return 2
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
