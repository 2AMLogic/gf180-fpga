"""Run the Step B table on the routed 9t-388-launch2 netlist (issue #400).

    python3 -I replay.py verify
    python3 -I replay.py run KLT NEW_OUTPUT_DIRECTORY

Use run.sh, which selects the PDK and the pinned klt. Three legs per case of
verification/stepb/benches.json, all through `klt functional-verification`:

  timed             routed netlist, archived SDF
  control           routed netlist, no SDF (zero delay)
  negative_control  RTL with the table's substitutions, no SDF

Exit 0: every timed case passes. Exit 3: every leg returned a verdict, the
controls behaved, and at least one timed case failed (a valid evaluation
result). Exit 2: replay error -- a hash, the annotation gate, a leg without a
verdict, a control that misbehaved, or a result that differs from run.json. run.sh also exits 2 when run.json is
unreadable.
"""

import gzip
import hashlib
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.dont_write_bytecode = True


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


gate = load("item7_stepb_gate", HERE / "gate.py")
item7 = load("item7_replay", HERE.parent / "item7" / "replay.py")
runner = load("verification_runner", ROOT / "verification/runner.py")

TABLE = "verification/stepb/benches.json"
RECORD = "verification/stepb/records/stepb-3stage.result.json"
PHYSICAL = "measurements/item5-stepb/reports/9t-388-launch2/physical/replay.json"
LIBRARY = "gf180mcu_fd_sc_mcu9t5v0"
TOP = "tb_logic_tile_3stage_bitstream"
DUT = "logic_tile_routed_3stage"
# runner.py / run.sh: the shape of a behavioral failure.
BEHAVIORAL = re.compile(
    rf"^FAIL: {TOP}\[.*[1-9][0-9]* failures, [0-9]+ perturbations survived"
)


class ReplayError(Exception):
    pass


def sha256(data):
    return "sha256:" + hashlib.sha256(data).hexdigest()


def sdf_bytes(root):
    """The uncompressed archived SDF, checked against the STA report."""
    here = root / "measurements/item7-stepb"
    (corner,) = json.loads((here / "sta.report.json").read_text())["corners"]
    name = Path(corner["sdf"]["path"]).name
    data = gzip.decompress((here / (name + ".gz")).read_bytes())
    if sha256(data) != corner["sdf"]["content_hash"]:
        raise ReplayError("archived SDF differs from the STA report's content_hash")
    return name, data


def verify(root=ROOT):
    """Check inputs.sha256, the archived SDF and the #397 physical hashes."""
    listing = root / "measurements/item7-stepb/inputs.sha256"
    for line in listing.read_text().splitlines():
        want, name = line.split(maxsplit=1)
        path = root / name
        if not path.is_file() or sha256(path.read_bytes()) != "sha256:" + want:
            raise ReplayError(f"inputs.sha256: {name} is missing or modified")
    physical = json.loads((root / PHYSICAL).read_text())
    for key, name in (("def_sha256", gate.DEF), ("netlist_sha256", gate.NETLIST)):
        if sha256((root / name).read_bytes()) != "sha256:" + physical[key]:
            raise ReplayError(f"{name} does not match {key} in {PHYSICAL}")
    return sdf_bytes(root)


def simulate(klt, out, case, leg, sources, sdf=None):
    work = out / "work" / case["id"] / leg
    build = work / "sim_build_icarus"
    build.mkdir(parents=True)
    # The bench reads its file arguments from vvp's cwd (see ../item7/replay.py).
    (build / "verification").symlink_to(ROOT / "verification", target_is_directory=True)
    tb = {
        "verilog_top": TOP,
        "pass_marker": f"PASS: {TOP}[",
        "fail_marker": "FAIL",
        "plusargs": case["plusargs"],
    }
    request = {
        "engine": "icarus",
        "hdl_toplevel": DUT,
        # Bench first: its timescale also applies to sources that declare none.
        "sources": [str(ROOT / case["bench"]), *map(str, sources)],
        "testbench": tb,
        "options": {"defines": {"STEPB_TILE": "1"}},
    }
    if sdf:
        tb["dut_instance"] = TOP + ".dut"
        request["options"]["sdf"] = {"file": str(sdf), "entries": "all"}
    item7.write_json(work / "request.json", request)
    raw = work / "report.json"
    with raw.open("w") as stdout:
        proc = subprocess.run(
            ["timeout", "--kill-after=5s", "300s", klt, "functional-verification",
             work / "request.json", "-o", work, "--format", "json"],
            stdout=stdout,
            stderr=subprocess.PIPE,
            text=True,
            check=False,
        )
    if proc.returncode not in (0, 3):
        raise ReplayError(
            f"{case['id']} {leg}: no verdict, klt exit {proc.returncode} "
            f"(124 is the 300 s timeout): {proc.stderr.strip()} {raw.read_text()[:2000]}"
        )
    report = json.loads(raw.read_text())
    env = report["environment"]
    if env["plusargs"] != case["plusargs"]:
        raise ReplayError(f"{case['id']} {leg}: klt did not use the table's plusargs")
    lines = (work / "test_icarus.log").read_text(errors="replace").splitlines()
    verdicts = [s for s in lines if s.startswith(("PASS:", "FAIL:", "ERROR"))]
    if not verdicts:
        raise ReplayError(f"{case['id']} {leg}: the bench ended without a verdict")
    passed = (
        proc.returncode == 0
        and report["status"] == "pass"
        and all(v.startswith(tb["pass_marker"]) for v in verdicts)
    )
    result = {
        "klt_exit": proc.returncode,
        "result": "pass" if passed else "fail",
        "baseline": next((s for s in lines if s.startswith("baseline:")), None),
        "bench_verdict": "\n".join(verdicts),
    }
    annotation = env["sdf"]
    if bool(annotation) != bool(sdf):
        raise ReplayError(f"{case['id']} {leg}: unexpected SDF state in the report")
    if sdf:
        if annotation["annotated"] is not True:
            raise ReplayError(f"{case['id']}: the SDF was not annotated")
        result["annotation"] = {
            "annotated": annotation["annotated"],
            "partial": annotation["partial"],
            "corner": annotation["corner"],
            "dropped": {k: v["count"] for k, v in sorted(annotation["dropped"].items())},
            "renamed_instances": len(annotation.get("renamed", [])),
            "cond_path_wrappers": len(annotation.get("cond_path_wrappers", [])),
        }
        if passed and (annotation["partial"] or annotation["dropped"]):
            result["result"] = "incomplete_annotation"
        result["report"] = f"reports/{case['id']}.json"
        shutil.copyfile(raw, out / result["report"])
    return result, (annotation or {}).get("renamed", [])


def comparable(record):
    """Everything a replay must reproduce (not tool banners or log hashes)."""
    keys = ("corner", "sdf_sha256", "netlist_sha256", "model_sha256", "annotation_gate")
    return {k: record.get(k) for k in keys} | {"cases": record.get("cases")}


def run(klt, out):
    name, data = verify()
    if out.exists():
        raise ReplayError(f"{out} already exists; use a new directory")
    (out / "work").mkdir(parents=True)
    (out / "reports").mkdir()
    sdf = out / "work" / name
    sdf.write_bytes(data)

    annotation_gate = gate.check(
        ROOT / gate.DEF, ROOT / gate.NETLIST, ROOT / gate.SPEF, ROOT / gate.REPORT
    )
    item7.write_json(out / "annotation-check.json", annotation_gate)
    if not annotation_gate["passed"]:
        raise ReplayError(f"annotation gate failed: {annotation_gate['failures']}")

    table = json.loads((ROOT / TABLE).read_text())
    cases = runner._expand_runs(table, ROOT / TABLE)
    expected = [r["id"] for r in json.loads((ROOT / RECORD).read_text())["runs"]]
    if [c["id"] for c in cases] != expected or len(cases) != 21:
        raise ReplayError(f"the table's IDs differ from the 21 in {RECORD}")

    netlist = ROOT / gate.NETLIST
    item7.NETLIST = netlist  # compiled_netlist_hash reads this module global
    lib = Path(os.environ["PDK_ROOT"]) / os.environ["PDK"] / "libs.ref" / LIBRARY / "verilog"
    models = [lib / "primitives.v", lib / (LIBRARY + ".v")]
    record = {
        "corner": "ss_125C_1v62",
        "sdf_sha256": sha256(data),
        "netlist_sha256": item7.digest(netlist),
        "model_sha256": {p.name: item7.digest(p) for p in models},
        "klt": subprocess.check_output([klt, "--version"], text=True).strip(),
        "icarus": subprocess.check_output(
            ["iverilog", "-V"], stderr=subprocess.DEVNULL, text=True
        ).splitlines()[0],
        "annotation_gate": annotation_gate["passed"],
        "cases": [],
    }
    for case in cases:
        row = {"id": case["id"], "plusargs": case["plusargs"]}
        for leg, annotate in (("control", None), ("timed", sdf)):
            row[leg], renamed = simulate(
                klt, out, case, leg, [*models, netlist], annotate
            )
            row[leg]["compiled_netlist_sha256"] = item7.compiled_netlist_hash(
                out / "work" / case["id"] / leg / "sim_build_icarus/sim.vvp", renamed
            )
        swaps = case["negative_control"]
        broken = [swaps.get(s, s) for s in case["sources"]]
        negative, _ = simulate(
            klt, out, case, "negative_control", [ROOT / s for s in broken]
        )
        negative["substitutions"] = swaps
        negative["source_sha256"] = {s: item7.digest(ROOT / s) for s in broken}
        row["negative_control"] = negative
        record["cases"].append(row)
        print(
            f"{case['id']}  control={row['control']['result']}  "
            f"timed={row['timed']['result']}  negative={negative['result']}",
            flush=True,
        )
        if row["control"]["result"] != "pass":
            raise ReplayError(f"{case['id']}: the zero-delay control did not pass")
        if negative["result"] != "fail" or not BEHAVIORAL.match(negative["bench_verdict"]):
            raise ReplayError(f"{case['id']}: the negative control did not fail behaviorally")
    item7.write_json(out / "run.json", record)
    return 0 if all(r["timed"]["result"] == "pass" for r in record["cases"]) else 3


def cases_by_id(cases, which):
    """Index the cases, requiring each Step B ID exactly once."""
    expected = [r["id"] for r in json.loads((ROOT / RECORD).read_text())["runs"]]
    ids = [c["id"] for c in cases or []]
    if sorted(ids) != sorted(expected):
        repeated = sorted({i for i in ids if ids.count(i) > 1})
        raise ReplayError(
            f"the {which} run.json must hold each of the {len(expected)} IDs in "
            f"{RECORD} once: {len(ids)} rows, repeated {repeated}"
        )
    return {c["id"]: c for c in cases}


def differences(recorded, replayed):
    """Name what differs between two run.json documents."""
    a, b = comparable(recorded), comparable(replayed)
    cases = cases_by_id(a.pop("cases"), "recorded")
    other = cases_by_id(b.pop("cases"), "replayed")
    found = [k for k in a if a[k] != b[k]]
    found += sorted(i for i in cases.keys() | other.keys() if cases.get(i) != other.get(i))
    return found


def main(argv):
    try:
        if argv == ["verify"]:
            verify()
            print("item7-stepb: inputs.sha256 and archived SDF verified")
            return 0
        if len(argv) == 3 and argv[0] == "run":
            return run(argv[1], Path(argv[2]).resolve())
        if len(argv) == 3 and argv[0] == "compare":
            recorded, replayed = (json.loads(Path(p).read_text()) for p in argv[1:])
            changed = differences(recorded, replayed)
            if changed:
                print(
                    f"item7-stepb: replay differs from the record: {changed}",
                    file=sys.stderr,
                )
                return 2
            print("item7-stepb: verdicts and annotation counts match the record")
            return 0
    except (ReplayError, OSError, ValueError, KeyError) as error:
        print(f"item7-stepb: replay error: {error}", file=sys.stderr)
        return 2
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
