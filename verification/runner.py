#!/usr/bin/env python3
"""Cold-start runner for a plain-Verilog bench table (Icarus Verilog).

Compiles and simulates every run of one bench table and enforces the two-leg
plan documented in verification/README.md:

  - good leg: the DUT must pass its bench (zero failures, a verdict).
  - negative-control leg: an entry with a `negative_control` is re-run against
    a deliberately broken DUT and must FAIL -- a bench that has never failed is
    not known to be able to.

Exit status is 0 only if every run behaves as expected; CI gates on it. A
machine-readable result (per-run pass/fail, tool versions, commit) is written
to <table dir>/sim_build/result.json.

Cold start (from a fresh clone; needs only iverilog/vvp on PATH):

    python3 -I verification/runner.py --vvp verification/item9/benches.json

The stamped benches under verification/common/ are self-checking Verilog.
`--vvp TABLE` compiles each table entry with iverilog and runs it under vvp. A
run passes only if vvp exits 0, prints a `PASS:` line and no line starting
`FAIL` or `ERROR`; a bench that ends without a verdict (e.g. an early $finish)
counts as a failure. Entries with a `negative_control` are re-run against the
broken DUT and must FAIL. The table must yield at least one run: a table with
no entries, or a `cases_from` index that holds no cases, is an error (exit 2)
before any simulation -- a verdict over zero runs is never a pass.
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent


def _cmd_version(cmd: list[str], pattern: str) -> str | None:
    exe = shutil.which(cmd[0])
    if exe is None:
        return None
    out = subprocess.run(cmd, capture_output=True, text=True).stdout
    m = re.search(pattern, out)
    return m.group(1) if m else out.strip().splitlines()[0] if out.strip() else "unknown"


def tool_versions() -> dict[str, str | None]:
    return {
        "icarus": _cmd_version(["iverilog", "-V"], r"version (\S+)"),
        "python": sys.version.split()[0],
    }


def git_commit() -> str:
    try:
        return subprocess.run(
            ["git", "rev-parse", "HEAD"], cwd=REPO, capture_output=True, text=True, check=True
        ).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return "unknown"


class TableError(Exception):
    """A --vvp table that cannot yield a verdict: no entries, or a `cases_from` index with no cases."""


def _expand_runs(table: dict, table_path: Path) -> list[dict]:
    """Expand `cases_from` entries ('<case> <design>' per line) into one run each.

    Raises TableError when the table has no entries or a `cases_from` index has
    no cases: a verdict over zero runs is an error, never a pass.
    """
    entries = table.get("runs", [])
    if not entries:
        raise TableError(f"bench table {table_path} lists no runs")
    runs = []
    for entry in entries:
        src = entry.get("cases_from")
        if src is None:
            runs.append(entry)
            continue
        cases = [line.split() for line in (REPO / src).read_text().splitlines() if line.strip()]
        if not cases:
            run_id = entry["id"]
            raise TableError(f"bench table {table_path}: run '{run_id}' expands to no runs; index {src} holds no cases")
        for case, design in cases:
            sub = {k: v for k, v in entry.items() if k != "cases_from"}
            sub["id"] = entry["id"].format(case=case, design=design)
            sub["plusargs"] = [a.format(case=case, design=design) for a in entry["plusargs"]]
            runs.append(sub)
    return runs


def _plusarg(arg: str) -> str:
    """Resolve a repo-relative path value in a +key=value plusarg against REPO."""
    key, sep, val = arg.partition("=")
    if sep and val.startswith(("verification/", "rtl/")):
        return f"{key}={REPO / val}"
    return arg


def run_vvp_leg(run: dict, sources: list[str], outdir: Path, timeout: int) -> dict:
    """Compile and run one bench; classify the verdict from its output."""
    outdir.mkdir(parents=True, exist_ok=True)
    vvp_file = outdir / "a.vvp"
    cmd = ["iverilog", *run["iverilog_args"]]
    for inc in run.get("includes", []):
        cmd += ["-I", str(REPO / inc)]
    cmd += ["-o", str(vvp_file), str(REPO / run["bench"]), *(str(REPO / s) for s in sources)]
    comp = subprocess.run(cmd, capture_output=True, text=True, cwd=REPO)
    if comp.returncode != 0:
        return {"result": "fail", "reason": "compile error", "detail": comp.stderr.strip()[-2000:]}
    args = [_plusarg(a) for a in run.get("plusargs", [])]
    try:
        sim = subprocess.run(["vvp", str(vvp_file), *args], capture_output=True, text=True, cwd=REPO, timeout=timeout)
    except subprocess.TimeoutExpired:
        return {"result": "fail", "reason": f"timeout after {timeout}s"}
    (outdir / "sim.log").write_text(sim.stdout + sim.stderr)
    lines = sim.stdout.splitlines()
    pass_lines = [l for l in lines if l.startswith("PASS:")]
    bad_lines = [l for l in lines if l.startswith(("FAIL", "ERROR"))]
    if sim.returncode != 0:
        reason = f"vvp exit {sim.returncode}"
    elif bad_lines:
        reason = bad_lines[0]
    elif not pass_lines:
        reason = "no PASS: verdict line (bench ended without a verdict)"
    else:
        return {"result": "pass", "verdict": pass_lines[-1]}
    return {"result": "fail", "reason": reason}


def main_vvp(args) -> int:
    table = json.loads(args.vvp.read_text())
    try:
        runs = _expand_runs(table, args.vvp)
    except TableError as e:
        print(f"ERROR: {e}", file=sys.stderr)
        return 2
    for r in runs:
        r["iverilog_args"] = table["iverilog_args"]
    ok = True
    results = []
    build = args.vvp.resolve().parent / "sim_build"
    for r in runs:
        print(f"=== {r['id']}: {r['bench']}")
        good = run_vvp_leg(r, r["sources"], build / r["id"] / "good", args.timeout)
        print(f"  good: {good['result'].upper()} {good.get('verdict', good.get('reason', ''))}")
        entry = {"id": r["id"], "bench": r["bench"], "plusargs": r.get("plusargs", []), "good": good}
        ok &= good["result"] == "pass"
        nc = r.get("negative_control")
        if nc:
            sources = [nc.get(s, s) for s in r["sources"]]
            broken = run_vvp_leg(r, sources, build / r["id"] / "broken", args.timeout)
            # a control that fails to compile never exercised the bench: not "caught"
            compile_err = broken.get("reason") == "compile error"
            caught = broken["result"] == "fail" and not compile_err
            label = "FAILED TO COMPILE (proves nothing; must fail at simulation)" if compile_err else "correctly FAILED" if caught else "DID NOT FAIL"
            print(f"  negative control: {label} ({broken.get('reason', broken.get('verdict', ''))})")
            entry["negative_control"] = {"expected": "fail", "ok": caught, **broken}
            ok &= caught
        results.append(entry)
    result = {
        "table": str(args.vvp.resolve().relative_to(REPO)),
        "commit": git_commit(),
        "tools": tool_versions(),
        "runs": results,
        "excluded": table.get("excluded", []),
        "overall": "pass" if ok else "fail",
    }
    out = args.result or build / "result.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(result, indent=2) + "\n")
    npass = sum(e["good"]["result"] == "pass" for e in results)
    print(f"\n{npass}/{len(results)} bench runs passed; {len(table.get('excluded', []))} excluded; result: {out}\nOVERALL: {'PASS' if ok else 'FAIL'}")
    return 0 if ok else 1


def main() -> int:
    p = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawTextHelpFormatter,
        allow_abbrev=False,
    )
    p.add_argument("--vvp", type=Path, required=True, help="plain-Verilog bench table (see above)")
    p.add_argument("--timeout", type=int, default=300, help="per-bench vvp timeout in seconds")
    p.add_argument("--result", type=Path, help="result JSON path (default <table dir>/sim_build/result.json)")
    args = p.parse_args()
    for tool in ("iverilog", "vvp"):
        if shutil.which(tool) is None:
            print(f"ERROR: {tool} not found on PATH; install Icarus Verilog (see verification/README.md)", file=sys.stderr)
            return 2
    return main_vvp(args)


if __name__ == "__main__":
    sys.exit(main())
