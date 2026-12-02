"""Run the stamped item 9 bitstream cases on the item 7 routed netlist."""

import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "verification"))
from runner import _expand_runs

BENCH = "verification/common/tb_logic_tile_bitstream.v"
TABLE = ROOT / "verification/item9/benches.json"
NETLIST = ROOT / "layout/logic_tile_routed_routed.v"


def digest(path):
    return "sha256:" + hashlib.sha256(path.read_bytes()).hexdigest()


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2) + "\n")


def compiled_netlist_hash(vvp, renames):
    # Icarus lists its input files at the end of the compiled program.
    table = vvp.read_text().partition("\n:file_names ")[2]
    sources = (Path(name) for name in re.findall(r'^\s*"(.+)";$', table, re.MULTILINE))
    matches = [src for src in sources if src.name == NETLIST.name]
    if len(matches) != 1:
        raise ValueError(f"{vvp}: expected one {NETLIST.name} in the Icarus file table")
    compiled = matches[0].read_bytes()
    expected = NETLIST.read_bytes()
    if renames:
        names = {r["from"].encode(): r["to"].encode() for r in renames}
        expected = re.sub(rb"\\(\S+)", lambda m: names.get(m[1], m[0]), expected)
    if compiled != expected:
        raise ValueError(f"{vvp}: compiled netlist differs from the expected bytes")
    return "sha256:" + hashlib.sha256(compiled).hexdigest()


def simulate(klt, out, case, models, sdf):
    mode = "sdf" if sdf else "control"
    work = out / "work" / case["id"] / mode
    build = work / "sim_build_icarus"
    build.mkdir(parents=True)
    # The bench reads its file arguments from vvp's cwd. Keep the exact table
    # arguments, including +mutate, even on hosts with long checkout paths.
    (build / "verification").symlink_to(ROOT / "verification", target_is_directory=True)
    top = Path(case["bench"]).stem
    tb = {
        "verilog_top": top,
        "pass_marker": f"PASS: {top}[",
        "fail_marker": "FAIL",
        "plusargs": case["plusargs"],
    }
    request = {
        "engine": "icarus",
        "hdl_toplevel": "logic_tile_routed",
        # Bench first: its 1ns/1ps timescale also applies to the GF180 timing models.
        "sources": [str(p) for p in [ROOT / case["bench"], *models, NETLIST]],
        "testbench": tb,
    }
    if sdf:
        tb["dut_instance"] = top + ".dut"
        request["options"] = {"sdf": {"file": str(sdf), "entries": "all"}}
    request_path = work / "request.json"
    write_json(request_path, request)
    raw = work / "report.json"
    with raw.open("w") as stdout:
        # Bound the whole process group, including vvp, for a hung case.
        command = [
            klt,
            "functional-verification",
            request_path,
            "-o",
            work,
            "--format",
            "json",
        ]
        proc = subprocess.run(
            ["timeout", "--kill-after=5s", "300s", *command],
            stdout=stdout,
            stderr=subprocess.PIPE,
            text=True,
            check=False,
        )
    transcript = work / "test_icarus.log"
    log = transcript.read_text(errors="replace") if transcript.exists() else ""
    lines = log.splitlines()
    verdicts = [line for line in lines if line.startswith(("PASS:", "FAIL:"))]
    result = {
        "klt_exit": proc.returncode,
        "baseline": next((s for s in lines if s.startswith("baseline:")), None),
        "bench_verdict": "\n".join(verdicts) or None,
    }
    if proc.returncode not in (0, 3):
        diagnostics = [proc.stderr.strip(), raw.read_text().strip()]
        if proc.returncode == 124:
            diagnostics.insert(0, "klt functional-verification exceeded 300 seconds")
        detail = (
            "\n".join(filter(None, diagnostics))
            or f"klt exited {proc.returncode} without a diagnostic"
        )
        result.update(result="unable_to_run", diagnostic=detail)
        return result

    report = json.loads(raw.read_text())
    env = report["environment"]
    if env["plusargs"] != case["plusargs"]:
        raise ValueError(f"{case['id']}: klt did not use the stamped plusargs")
    annotation = env["sdf"]
    if sdf:
        dest = Path("reports") / (case["id"] + ".json")
        shutil.copyfile(raw, out / dest)
        result["report"] = str(dest)
    else:
        result["sdf"] = annotation
        if annotation is not None:
            raise ValueError("zero-delay control reports an SDF")
    result["compiled_netlist_sha256"] = compiled_netlist_hash(
        build / "sim.vvp", (annotation or {}).get("renamed", [])
    )
    if (
        proc.returncode
        or report["status"] != "pass"
        or not verdicts
        or not all(v.startswith(tb["pass_marker"]) for v in verdicts)
    ):
        result["result"] = "fail"
        if not verdicts:
            result["diagnostic"] = report["tests"]
    elif sdf and not (
        annotation
        and annotation["annotated"] is True
        and annotation["partial"] is False
        and not annotation["dropped"]
    ):
        result["result"] = "incomplete_annotation"
    else:
        result["result"] = "pass"
    return result


def main(klt, out, sdf):
    sta = json.loads((HERE / "sta.report.json").read_text())
    (corner,) = sta["corners"]
    if digest(sdf) != corner["sdf"]["content_hash"]:
        raise ValueError("SDF bytes differ from the STA output")
    library = json.loads((HERE / "sta.request.json").read_text())["pdk"]["cell_library"]
    pdk = sta["provenance"]["pdk"]["name"]
    lib = Path(os.environ["PDK_ROOT"]) / pdk / "libs.ref" / library / "verilog"
    models = [lib / "primitives.v", lib / (library + ".v")]
    runs = _expand_runs(json.loads(TABLE.read_text()), TABLE)
    cases = [r for r in runs if r["bench"] == BENCH]
    if not cases:
        raise ValueError("the item 9 table contains no bitstream cases")
    record = {
        "corner": corner["corner"],
        "sdf_sha256": digest(sdf),
        "netlist_sha256": digest(NETLIST),
        "model_sha256": {p.name: digest(p) for p in models},
        "klt": subprocess.check_output([klt, "--version"], text=True).strip(),
        "icarus": subprocess.check_output(
            ["iverilog", "-V"], stderr=subprocess.DEVNULL, text=True
        ).splitlines()[0],
        "cases": [],
    }
    passed = True
    for case in cases:
        row = {"id": case["id"], "plusargs": case["plusargs"]}
        row["control"] = simulate(klt, out, case, models, None)
        row["sdf"] = simulate(klt, out, case, models, sdf)
        record["cases"].append(row)
        control, timed = row["control"]["result"], row["sdf"]["result"]
        passed &= control == timed == "pass"
        print(f"{case['id']}  control={control}  sdf={timed}", flush=True)
    write_json(out / "run.json", record)
    return 0 if passed else 3


if __name__ == "__main__":
    executable, output, sdf_name = sys.argv[1:]
    sys.exit(main(executable, Path(output), Path(output) / "work" / sdf_name))
