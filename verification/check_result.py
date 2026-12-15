#!/usr/bin/env python3
"""Independently verify a runner result JSON.

    python3 -I verification/check_result.py RESULT.json [--icarus VERSION]

Re-reads the report `verification/runner.py --vvp TABLE` wrote and judges the
serialized result on its own, independently of the runner's exit code (issue
#35). One verifier serves both CI bench tables (issue #312): the item-9 cold
start (verification/item9/benches.json) and the 2x2 fabric bench
(verification/fabric/benches.json), which the runner writes in the same shape.

Exit 0 only if the report shows all of:

  - `overall` is "pass";
  - at least one run, and every run's good leg passed;
  - at least one negative control, and every control was expected to fail,
    did fail, is recorded as caught (`ok` true) and failed at simulation, not
    at compile: a control that never compiled proves nothing about the bench;
  - with --icarus, the Icarus version that actually ran is that version
    (CI passes the setup-icarus pin, ICARUS_VERSION, for item 9).

Every failed check is named on stderr (all of them, not only the first) and
the exit is 1. A report that is missing, unreadable or not an object fails the
same way. An empty --icarus fails too: the pin is checked or the call is
wrong, never skipped.

Standard library only. verification/test-check-result.sh is the regression net.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path


def _dict(value) -> dict:
    """A mapping, or {} for anything else: a malformed entry reads as absent, never crashes."""
    return value if isinstance(value, dict) else {}


def check(report: dict, expected_icarus: str | None) -> list[str]:
    """Return one problem string per failed check; empty means the report is sound."""
    problems = []
    if report.get("overall") != "pass":
        problems.append(f"overall verdict is {report.get('overall')!r}, not 'pass'")
    if expected_icarus is not None:
        got = _dict(report.get("tools")).get("icarus")
        if got is None:
            problems.append(f"report records no Icarus version; expected {expected_icarus!r}")
        elif got != expected_icarus:
            problems.append(f"Icarus {got!r} ran; expected {expected_icarus!r}")
    runs = report.get("runs")
    if not isinstance(runs, list) or not runs:
        problems.append("no bench ran")
        return problems
    controls = []
    for run in runs:
        run = _dict(run)
        if _dict(run.get("good")).get("result") != "pass":
            problems.append(f"bench {run.get('id')!r}: good leg did not pass")
        if "negative_control" in run:
            controls.append((run.get("id"), _dict(run["negative_control"])))
    if not controls:
        problems.append("no negative control in the report")
    for run_id, control in controls:
        where = f"bench {run_id!r}: negative control"
        if control.get("expected") != "fail":
            problems.append(f"{where} expected {control.get('expected')!r}, not 'fail'")
        if control.get("result") != "fail":
            problems.append(f"{where} did not fail (result {control.get('result')!r}); it must fail at simulation")
        elif control.get("reason") == "compile error":
            problems.append(f"{where} failed to compile, which proves nothing; it must fail at simulation")
        if control.get("ok") is not True:
            problems.append(f"{where} not recorded as caught (ok {control.get('ok')!r})")
    return problems


def main() -> int:
    p = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawTextHelpFormatter,
        allow_abbrev=False,
    )
    p.add_argument("result", type=Path, help="result JSON written by verification/runner.py --vvp")
    p.add_argument("--icarus", help="Icarus Verilog version the report must show (CI: the setup-icarus pin)")
    args = p.parse_args()
    where = str(args.result)
    if args.icarus is not None and not args.icarus:
        print(f"ERROR: {where}: --icarus was given an empty version; pass the pinned ICARUS_VERSION", file=sys.stderr)
        return 1
    try:
        report = json.loads(args.result.read_text())
    except (OSError, ValueError) as e:
        print(f"ERROR: {where}: cannot read result JSON: {e}", file=sys.stderr)
        return 1
    if not isinstance(report, dict):
        print(f"ERROR: {where}: result JSON is not an object", file=sys.stderr)
        return 1
    problems = check(report, args.icarus)
    for problem in problems:
        print(f"ERROR: {where}: {problem}", file=sys.stderr)
    if problems:
        return 1
    print(
        f"{where}: {len(report['runs'])} bench run(s) passed, "
        f"{sum('negative_control' in _dict(r) for r in report['runs'])} negative control(s) failed as required, "
        f"{len(report.get('excluded') or [])} excluded"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
