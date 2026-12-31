"""Annotation gate for the Step B SDF's STA run (issue #400).

    python3 -I measurements/item7-stepb/gate.py [--json OUT.json]

Runs measurements/check_spef_annotation.py, unchanged, on the DEF, SPEF and STA
report, and records its strict result. That checker fails this pair because
OpenSTA counts the output of each clock-load cell as an unannotated driver.
Those outputs have no net, so no SPEF can annotate them. This gate accepts them,
and only them, after checking the DEF and the routed netlist connect the cell's
input alone. Every other strict failure stays a failure.

Exit 0 when the gate passes, 1 when it fails, 2 on a parse error.
"""

import argparse
import importlib.util
import json
import re
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]

DEF = "measurements/item5-stepb/work/9t-388-launch2/logic_tile_routed_3stage.def"
NETLIST = "measurements/item5-stepb/work/9t-388-launch2/logic_tile_routed_3stage.v"
SPEF = "measurements/item5-stepb/reports/9t-388-launch2/logic_tile_routed_3stage.spef"
REPORT = "measurements/item7-stepb/sta.report.json"

NETS = 504
PORTS = 193
FLOATING = [f"clkload{i}/ZN" for i in range(7)]
# The strict checker's only admissible corner failures.
ACCEPTED_FAILURE = re.compile(r"^7 (unannotated|floating) driver\(s\): ")


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    sys.dont_write_bytecode = True
    spec.loader.exec_module(module)
    return module


checker = load("check_spef_annotation", HERE.parent / "check_spef_annotation.py")


def netless_failures(def_text, netlist_text, driver):
    """`driver` (instance/pin) must have no net in the DEF or the netlist.

    Both DEF net sections count, and so does a special net's `( * pin )`.
    """
    instance, pin = driver.split("/")
    failures = []
    nets = "".join(
        def_text.partition(f"\n{section} ")[2].partition(f"\nEND {section}")[0]
        for section in ("NETS", "SPECIALNETS")
    )
    pins = [
        p
        for i, p in re.findall(r"\(\s*(\S+)\s+(\S+)\s*\)", nets)
        if i == instance or (i == "*" and p == pin)
    ]
    if not pins:
        failures.append(f"{instance}: not connected by any DEF net")
    if pin in pins:
        failures.append(f"{driver}: a DEF net connects it")
    cells = re.findall(
        rf"^\s*gf180mcu_\S+\s+{re.escape(instance)}\s*\((.*?)\);",
        netlist_text,
        re.MULTILINE | re.DOTALL,
    )
    if len(cells) != 1:
        failures.append(f"{instance}: {len(cells)} netlist instances, expected 1")
    elif re.findall(r"\.(\w+)\s*\(", cells[0]) != ["I"]:
        failures.append(f"{instance}: the netlist connects more than its input I")
    return failures


def check(def_path, netlist_path, spef_path, report_path):
    """Return the gate record; record["passed"] is the verdict."""
    with tempfile.TemporaryDirectory() as tmp:
        strict_json = Path(tmp) / "strict.json"
        strict_exit = checker.main(
            ["--def", str(def_path), "--spef", str(spef_path),
             "--report", str(report_path), "--json", str(strict_json)]
        )
        if strict_exit == 2:
            raise ValueError("the strict checker could not parse its inputs")
        strict = json.loads(strict_json.read_text())

    failures = list(strict["static_failures"])
    stats = strict["static"]
    for key, want in (("def_nets", NETS), ("def_pins", PORTS), ("spef_ports", PORTS)):
        if stats[key] != want:
            failures.append(f"{key} is {stats[key]}, expected {want}")
    # Report-level failures are strings; corner failures are {corner, message}.
    for entry in strict["reports"]:
        for f in entry["failures"]:
            message = f["message"] if isinstance(f, dict) else f
            if not (isinstance(f, dict) and ACCEPTED_FAILURE.match(message)):
                failures.append(message)

    report = json.loads(Path(report_path).read_text())
    if report.get("spef_content_hash") != checker.sha256_file(spef_path):
        failures.append("the STA report did not read this SPEF")
    corners = report.get("corners") or []
    if [c.get("corner") for c in corners] != ["ss_125C_1v62"]:
        failures.append("the STA report must hold exactly ss_125C_1v62")
    annotation = {}
    for corner in corners:
        annotation = corner.get("spef_annotation") or {}
        for key, want in (
            ("nets_annotated", NETS),
            ("nets_total", NETS),
            ("design_nets_annotated", NETS),
            ("design_nets_total", NETS),
            ("annotation_complete", True),
            ("reader_warning_count", 0),
            ("partially_unannotated_driver_count", 0),
            ("unannotated_driver_count", len(FLOATING)),
            ("floating_driver_count", len(FLOATING)),
        ):
            if annotation.get(key) != want:
                failures.append(f"{key} is {annotation.get(key)!r}, expected {want!r}")
        if sorted(annotation.get("floating_driver_sample") or []) != FLOATING:
            failures.append("the floating drivers are not clkload0/ZN..clkload6/ZN")
        extra = set(annotation.get("unannotated_driver_sample") or []) - set(FLOATING)
        if extra:
            failures.append(f"additional unannotated driver(s): {sorted(extra)}")

    def_text = Path(def_path).read_text()
    netlist_text = Path(netlist_path).read_text()
    for driver in FLOATING:
        failures += netless_failures(def_text, netlist_text, driver)

    return {
        "passed": not failures,
        "failures": failures,
        "strict_checker": {
            "exit": strict_exit,
            "passed": strict["passed"],
            "static_failures": strict["static_failures"],
            "report_failures": [f for r in strict["reports"] for f in r["failures"]],
        },
        "accepted_netless_drivers": FLOATING,
        "def_nets": stats["def_nets"],
        "spef_nets_with_cap": stats["def_nets"]
        - len(stats["nets_missing_dnet"])
        - len(stats["nets_without_cap"]),
        "def_pins": stats["def_pins"],
        "spef_ports": stats["spef_ports"],
        "sta_annotation": {
            k: annotation.get(k)
            for k in (
                "nets_annotated",
                "design_nets_total",
                "annotation_complete",
                "reader_warning_count",
                "partially_unannotated_driver_count",
                "unannotated_driver_count",
                "floating_driver_count",
            )
        },
    }


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--json", type=Path, help="also write the gate record here")
    args = ap.parse_args(argv)
    try:
        record = check(ROOT / DEF, ROOT / NETLIST, ROOT / SPEF, ROOT / REPORT)
    except (OSError, ValueError) as error:
        print(f"item7-stepb gate: error: {error}", file=sys.stderr)
        return 2
    if args.json:
        args.json.write_text(json.dumps(record, indent=2) + "\n")
    for failure in record["failures"]:
        print(f"item7-stepb gate: FAIL: {failure}", file=sys.stderr)
    if not record["passed"]:
        return 1
    print(
        f"item7-stepb gate: ok: {NETS} nets annotated, {PORTS} ports; strict checker "
        f"exit {record['strict_checker']['exit']}, accepted 7 netless clock-load outputs"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
