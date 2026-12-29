#!/usr/bin/env python3
"""Render (or check) the ADR-0007 Step A summary from the committed reports.

    python3 -I measurements/item5-stepa/summarize.py           # write summary.md
    python3 -I measurements/item5-stepa/summarize.py --check   # fail if stale

Reads only the committed records under measurements/ (never the scratch tree
they were produced in) and writes summary.md beside this script:

  - one row per run: floorplan, utilization, routing / antenna results and
    the SPEF net-annotation counts;
  - per-corner setup and hold slack of each run, LEF-only and SPEF, next to
    the committed unpipelined baseline of the same library (item5-24um for
    the 7-track library, item5-timing-iteration v6 for the 9-track library);
  - the worst path of every pipeline stage ADR-0007 names, at the two slow
    corners, LEF-only and SPEF, with its stage-by-stage cell delays;
  - the worst hold path of every stage at the fastest corner;
  - the Step A repair attempts of issue #373: every `7t-190x27-*` run beside
    its request's settings, with the per-stage worst setup slack of each, and
    whether it meets the issue's Step B gate (every non-LUT path and hold
    nonnegative at all 15 corners, the LUT stage alone failing setup);
  - per-corner timing and the SPEF setup and hold minima of every stage of
    the selected repair, with the determining corner and path.
"""
import json
import math
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
MEAS = HERE.parent
OUT = HERE / "summary.md"
RUNS = ("7t-190x27", "9t-205x25")
# Grade every repair request, so removing a report cannot drop that attempt.
REPAIR = tuple(sorted(p.name.removeprefix("par-").removesuffix(".request.json")
                      for p in (HERE / "requests").glob("par-7t-190x27-*.request.json")))
SELECTED = "7t-190x27-p18s3"
NON_LUT = ("stage1-port", "stage1-loop", "output", "track-hop")
LUT_STAGES = ("lut", "lut-cfg")
STEPB_GATE_CORNER = "ss_125C_1v62"
BASE = {
    "7t-190x27": (MEAS / "item5-24um/sta-lef-only.report.json", MEAS / "item5-24um-fullspef/sta-spef.report.json"),
    "9t-205x25": (
        MEAS / "item5-timing-iteration/reports/v6/sta-lef-only.report.json",
        MEAS / "item5-timing-iteration/reports/v6/sta-spef.report.json",
    ),
}
BASE_NAME = {"7t-190x27": "item5-24um (SPEF: item5-24um-fullspef)",
             "9t-205x25": "item5-timing-iteration v6 (its SPEF column is partially annotated, #347)"}
LIB = {"7t": "gf180mcu_fd_sc_mcu7t5v0", "9t": "gf180mcu_fd_sc_mcu9t5v0"}
SETUP_CORNERS = ("ss_125C_1v62", "ss_n40C_1v62")
HOLD_CORNER = "ff_n40C_5v50"
STAGES = ("stage1-port", "stage1-loop", "lut", "lut-cfg", "output", "track-hop")
STAGE_DOC = {
    "stage1-port": "input stage: port or cfg -> u_sm input mux -> input register",
    "stage1-loop": "BEL output register -> u_sm input mux -> input register (no such path in the tile)",
    "lut": "LUT stage: input register -> LUT4 mux tree -> BEL output register",
    "lut-cfg": "LUT stage from cfg: LUT-init port -> LUT4 mux tree -> BEL output register",
    "output": "output stage: BEL output register -> u_sm output mux -> output port",
    "track-hop": "track-to-track hop: input port -> u_sm output mux -> output port",
}


def load(path):
    return json.loads(Path(path).read_text())


def corners(report):
    return {c["corner"]: c for c in report["corners"]}


# Use the pre-registered request, independently of either timing report.
GRADED_CORNERS = tuple(load(MEAS / "item5-24um/sta-lef-only.request.json")["pdk"]["corners"])


def worst_path(section):
    if section.strip() == "No paths found.":
        return None
    slack = re.search(r"^\s+(-?[\d.]+)\s+slack \((MET|VIOLATED)\)$", section, re.M)
    start = re.search(r"^Startpoint: (\S+)", section, re.M)
    end = re.search(r"^Endpoint: (\S+)", section, re.M)
    arrival = re.search(r"^ +([\d.]+)\s+data arrival time$", section, re.M)
    if not all((slack, start, end, arrival)):
        raise ValueError("incomplete worst-path query")
    cells = re.findall(r"^\s+([\d.]+)\s+[\d.]+ [\^v] (\S+) \((\S+)\)", section, re.M)
    return {
        "slack": float(slack[1]), "met": slack[2] == "MET",
        "start": start[1], "end": end[1], "arrival": float(arrival[1]),
        "cells": [(float(d), pin, cell.split("__")[-1]) for d, pin, cell in cells],
    }


def violating_endpoints(section):
    if section.strip() == "No paths found.":
        return set()
    _, separator, rows = section.partition("------------------------------------------------------------\n")
    if not separator or not rows.strip():
        raise ValueError("incomplete endpoint listing")
    endpoints = set()
    for line in rows.strip().splitlines():
        match = re.fullmatch(r"(\S+) \([^)]+\)\s+[-.\d]+\s+[-.\d]+\s+[-.\d]+ \((MET|VIOLATED)\)", line)
        if not match:
            raise ValueError(f"unrecognized endpoint row: {line}")
        if match[2] == "VIOLATED":
            endpoints.add(match[1])
    return endpoints


def parse_stages(path, expected=STAGES):
    """Read each of the three report_checks queries, including explicit no-path results."""
    path = Path(path)
    txt = path.read_text()
    if "KLT_STAGES_END" not in txt.splitlines() or re.search(r"^(?:ERROR|\[ERROR)\b", txt, re.M):
        raise ValueError(f"{path.name}: incomplete or failed stage query")
    out = {}
    for block in txt.split("===KLT_STAGE_BEGIN ")[1:]:
        name, _, body = block.partition("===\n")
        body, end, _ = body.partition(f"===KLT_STAGE_END {name}===")
        setup, listing, rest = body.partition(f"--- {name}: endpoints with setup slack <= 0 ---\n")
        viol, minimum, hold = rest.partition(f"--- {name}: worst hold path ---\n")
        if not all((end, listing, minimum)) or name in out:
            raise ValueError(f"{path.name}: incomplete or duplicate {name} stage")
        try:
            setup, hold = worst_path(setup), worst_path(hold)
            endpoints = violating_endpoints(viol)
            if (setup is None) != (hold is None) or (setup is None and name != "stage1-loop"):
                raise ValueError("missing setup or hold path")
            if bool(endpoints) != bool(setup and (setup["slack"] < 0 or not setup["met"])):
                raise ValueError("worst setup path disagrees with violating-endpoint listing")
        except ValueError as exc:
            raise ValueError(f"{path.name}: {name}: {exc}") from exc
        out[name] = {"setup": setup, "endpoints": endpoints, "hold": hold}
    if set(out) != set(expected):
        raise ValueError(f"{path.name}: expected stage queries {expected}, got {tuple(out)}")
    return out


def settings(base, run):
    """The knobs of a par request, as text: seed, repair period and the overrides of issue #373."""
    req = load(base / f"requests/par-{run}.request.json")
    cons = req["constraints"]
    parts = [f"seed {req['seed']}", f"repair period {cons['clock_period_ns']:g} ns"]
    if "placement_density" in req:
        parts.append(f"placement density {req['placement_density']:g}")
    if "interconnect_corner" in req["pdk"]:
        parts.append(f"interconnect corner {req['pdk']['interconnect_corner']}")
    if "max_fanout" in cons:
        parts.append(f"max fanout {cons['max_fanout']:g}")
    if "cts_buffer" in req.get("library", {}):
        parts.append(f"CTS buffer {req['library']['cts_buffer'].split('__')[-1]}")
    if req.get("route_critical_nets_percentage"):
        parts.append(f"route critical nets {req['route_critical_nets_percentage']} %")
    if req["netlist"].endswith("_sized.v"):
        parts.append("sized netlist (`size-output-drivers.py`)")
    return ", ".join(parts)


def grade_corner(directory, mode, c, non_lut):
    """Return unmet conditions and whether a LUT setup failure was measured."""
    corner = c["corner"]
    where = f"at `{corner}` ({mode})"
    if c["timing_status"] != "constrained" or c["constraint_completeness"]["status"] != "complete":
        return [f"incomplete timing constraints {where}"], False

    slack, hold = c["worst_slack_ns"], c["worst_hold_slack_ns"]
    count, hold_count = c["setup_violation_count"], c["hold_violation_count"]
    if (not all(type(v) in (int, float) and math.isfinite(v) for v in (slack, hold))
            or not all(type(n) is int and n >= 0 for n in (count, hold_count))):
        return [f"missing or invalid whole-tile timing metrics {where}"], False
    unmet = []
    if hold < 0 or hold_count:
        unmet.append(f"hold {hold:+.4f} ns, {hold_count} violating endpoint(s) {where}")
    if (slack < 0) != (count > 0):
        unmet.append(f"whole-tile setup slack and violation count inconsistent {where}")

    path = directory / f"anatomy/stages-{corner}-{mode}.txt"
    if not path.exists():
        if count:
            unmet.append(f"{count} violating endpoint(s) without a stage report {where}")
        return unmet, False
    stages = parse_stages(path)
    # A BEL D pin can violate through both the registered and cfg LUT paths.
    endpoints = set().union(*(stage["endpoints"] for stage in stages.values()))
    if len(endpoints) != count:
        unmet.append(f"stage queries account for {len(endpoints)} of {count} violating endpoints {where}")
    for name, stage in stages.items():
        if stage["hold"] and (stage["hold"]["slack"] < 0 or not stage["hold"]["met"]):
            unmet.append(f"`{name}` fails hold {where}")
        if name in non_lut and stage["endpoints"]:
            unmet.append(f"`{name}` {len(stage['endpoints'])} violating endpoint(s) {where}")
    return unmet, any(stages[name]["endpoints"] for name in LUT_STAGES)


def gate(base, run, stages_list=NON_LUT):
    """Only the SPEF measurement can establish the required slow-corner LUT failure."""
    directory = base / "reports" / run
    unmet = []
    spef_lut_fails = False
    for mode, filename in (("lef", "sta-lef-only.report.json"), ("spef", "sta-spef.report.json")):
        try:
            report = load(directory / filename)
            by_corner = corners(report)
            if (report["status"] != "ok" or len(report["corners"]) != len(GRADED_CORNERS)
                    or set(by_corner) != set(GRADED_CORNERS)):
                unmet.append(f"{mode} requires a successful report with all 15 distinct pre-registered corners")
                continue
            for corner, c in by_corner.items():
                reasons, lut_fails = grade_corner(directory, mode, c, stages_list)
                unmet.extend(reasons)
                if mode == "spef" and corner == STEPB_GATE_CORNER:
                    spef_lut_fails = lut_fails
        except (OSError, KeyError, ValueError) as exc:
            unmet.append(f"incomplete {mode} evidence: {exc}")
    if not spef_lut_fails:
        unmet.append(f"no demonstrated SPEF LUT setup failure at `{STEPB_GATE_CORNER}`")
    return not unmet, unmet


def fmt(value, digits=3):
    return "n/a" if value is None else f"{value:+.{digits}f}"


def cells_text(cells):
    return " -> ".join(f"{cell} {delay:.2f}" for delay, _pin, cell in cells if delay > 0)


def render():
    lines = [
        "# ADR-0007 Step A summary (issue #346)",
        "",
        "Generated by `measurements/item5-stepa/summarize.py` from the committed reports;",
        "`--check` fails when this file is stale. Every number is read from a record;",
        "nothing here is typed by hand.",
        "",
    ]
    # --- runs -----------------------------------------------------------------
    lines += ["## Runs", "", "| run | library | core (um2) | die (um2) | synth cell area (um2) | utilization | route DRC | antenna | unrouted | GR overflow | detailed route | SPEF nets annotated |",
              "|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|"]
    for run in RUNS:
        lib = run.split("-")[0]
        synth = load(HERE / f"reports/{lib}/synth.json")
        par = load(HERE / f"reports/{run}/par.json")
        sta = corners(load(HERE / f"reports/{run}/sta-spef.report.json"))
        ann = next(iter(sta.values()))["spef_annotation"]
        dr = par["congestion"]["detailed_route"]
        nc, nr = run.split("-")[1].split("x")
        lines.append(
            f"| `{run}` ({nc} x {nr} sites) | `{LIB[lib]}` | {par['core_area_um2']:.1f} | {par['die_area_um2']:.1f} | "
            f"{synth['area_um2']:.2f} | {par['utilization_pct']:.2f} % | {par['route_drc_violation_count']} | "
            f"{par['antenna_violation_count']} | {par['congestion']['completeness']['unrouted_net_count']} | "
            f"{par['congestion']['global_route']['total_overflow']} | "
            f"{dr['iteration_count']} iterations, {dr['first_iteration_drc_violation_count']} -> 0, converged={dr['converged']} | "
            f"{ann['design_nets_annotated']} of {ann['design_nets_total']} ({ann['design_nets_total'] - ann['design_nets_annotated']} without) |"
        )
    failed = load(HERE / "reports/9t-190x21/par.json")
    lines += [
        "",
        f"Synthesis cell counts: " + "; ".join(
            f"`{lib}` {load(HERE / f'reports/{lib}/synth.json')['instance_count']} cells, "
            f"{sum(v for k, v in load(HERE / f'reports/{lib}/synth.json')['instance_counts_by_type'].items() if 'dff' in k)} flip-flops"
            for lib in ("7t", "9t")
        ) + ".",
        "",
        f"`9t-190x21` (the committed tile's core on the 9-track library) did not complete: "
        f"`{failed['error']['message'].split(' -- ')[0]}` (`reports/9t-190x21/par.json`). The synthesized "
        f"9-track cell area, {load(HERE / 'reports/9t/synth.json')['area_um2']:.1f} um2, is "
        f"{100 * load(HERE / 'reports/9t/synth.json')['area_um2'] / 11261.4:.1f} % of that core before any repair.",
        "",
    ]
    # --- per corner -----------------------------------------------------------
    for run in RUNS:
        base_lef = corners(load(BASE[run][0]))
        base_spef = corners(load(BASE[run][1]))
        lef = corners(load(HERE / f"reports/{run}/sta-lef-only.report.json"))
        spef = corners(load(HERE / f"reports/{run}/sta-spef.report.json"))
        lines += [
            f"## Per corner: `{run}` next to the committed baseline",
            "",
            f"Baseline: `{BASE_NAME[run]}` (unpipelined committed tile, same library, same pre-registered "
            "constraints: 20 ns on `clk`, I/O delays 0, ideal clock, all 15 corners, no exclusion). Slack in ns.",
            "",
            "| corner | baseline setup LEF | Step A setup LEF | baseline setup SPEF | Step A setup SPEF | Step A hold LEF | Step A hold SPEF | Step A setup-violating endpoints LEF / SPEF | Step A worst setup path (SPEF) |",
            "|---|---:|---:|---:|---:|---:|---:|---:|---|",
        ]
        for corner in lef:
            b_l, b_s, l, s = base_lef[corner], base_spef[corner], lef[corner], spef[corner]
            w = s["worst_setup_path"]
            path = f"{w['startpoint']} -> {w['endpoint']}" if w["status"] == "ok" else w["status"]
            lines.append(
                f"| `{corner}` | {fmt(b_l['worst_slack_ns'])} | {fmt(l['worst_slack_ns'])} | {fmt(b_s['worst_slack_ns'])} | "
                f"{fmt(s['worst_slack_ns'])} | {fmt(l['worst_hold_slack_ns'], 4)} | {fmt(s['worst_hold_slack_ns'], 4)} | "
                f"{l['setup_violation_count']} / {s['setup_violation_count']} | `{path}` ({w['check_type']}) |"
            )
        for name, rep in (("LEF", lef), ("SPEF", spef)):
            failing = [c for c in rep.values() if c["setup_violation_count"] > 0]
            ann = next(iter(rep.values()))["spef_annotation"]
            annot = (
                f"SPEF annotation {ann['design_nets_annotated']} of {ann['design_nets_total']} design nets "
                f"({ann['design_nets_total'] - ann['design_nets_annotated']} without; {ann['unannotated_driver_count']} unannotated "
                f"drivers, {ann['reader_warning_count']} reader warnings, `annotation_complete` {str(ann['annotation_complete']).lower()})"
                if ann else "no parasitics (LEF-only)"
            )
            lines.append(
                f"\n{name}: {len(rep) - len(failing)} of {len(rep)} corners pass setup"
                + ("" if not failing else " (fail: " + ", ".join(f"`{c['corner']}` {c['worst_slack_ns']:+.3f} ns, TNS {c['total_negative_slack_ns']:.3f} ns" for c in failing) + ")")
                + f"; hold >= {min(c['worst_hold_slack_ns'] for c in rep.values()):+.4f} ns everywhere; "
                f"{sum(1 for c in rep.values() if c['timing_status'] != 'constrained')} corners not `constrained`; "
                f"{annot}."
            )
        lines.append("")
    # --- per stage ------------------------------------------------------------
    for run in RUNS:
        lines += [f"## Per stage: `{run}`", ""]
        lines += [f"- `{s}`: {STAGE_DOC[s]}." for s in STAGES]
        lines += ["", "Worst setup slack per stage in ns at the slow corners, LEF-only and with the SPEF "
                  "(`reports/<run>/anatomy/stages-<corner>-{lef,spef}.txt`); the stage-by-stage cell delays "
                  "of the worst SPEF path at `ss_125C_1v62` follow in ns.", "",
                  "| stage | `ss_125C_1v62` LEF | `ss_125C_1v62` SPEF | violating endpoints | `ss_n40C_1v62` LEF | `ss_n40C_1v62` SPEF | violating endpoints |",
                  "|---|---:|---:|---:|---:|---:|---:|"]
        parsed = {(corner, mode): parse_stages(HERE / f"reports/{run}/anatomy/stages-{corner}-{mode}.txt")
                  for corner in SETUP_CORNERS for mode in ("lef", "spef")}
        for stage in STAGES:
            a_l = parsed[("ss_125C_1v62", "lef")][stage]
            a_s = parsed[("ss_125C_1v62", "spef")][stage]
            b_l = parsed[("ss_n40C_1v62", "lef")][stage]
            b_s = parsed[("ss_n40C_1v62", "spef")][stage]
            lines.append(
                f"| `{stage}` | {fmt(a_l['setup']['slack'] if a_l['setup'] else None)} | {fmt(a_s['setup']['slack'] if a_s['setup'] else None)} | "
                f"{len(a_l['endpoints'])} / {len(a_s['endpoints'])} | {fmt(b_l['setup']['slack'] if b_l['setup'] else None)} | "
                f"{fmt(b_s['setup']['slack'] if b_s['setup'] else None)} | {len(b_l['endpoints'])} / {len(b_s['endpoints'])} |"
            )
        lines += ["", f"Worst SPEF path at `ss_125C_1v62`, stage by stage:", ""]
        for stage in STAGES:
            s = parsed[("ss_125C_1v62", "spef")][stage]["setup"]
            if not s:
                lines.append(f"- `{stage}`: no path.")
                continue
            lines.append(
                f"- `{stage}`: `{s['start']}` -> `{s['end']}`, arrival {s['arrival']:.3f} ns, slack {s['slack']:+.3f} ns: "
                f"{cells_text(s['cells'])}."
            )
        lines += ["", f"Worst SPEF path at `ss_n40C_1v62`, stage by stage:", ""]
        for stage in STAGES:
            s = parsed[("ss_n40C_1v62", "spef")][stage]["setup"]
            if not s:
                continue
            lines.append(
                f"- `{stage}`: `{s['start']}` -> `{s['end']}`, arrival {s['arrival']:.3f} ns, slack {s['slack']:+.3f} ns: "
                f"{cells_text(s['cells'])}."
            )
        hold = {mode: parse_stages(HERE / f"reports/{run}/anatomy/stages-{HOLD_CORNER}-{mode}.txt") for mode in ("lef", "spef")}
        lines += ["", f"Worst hold slack per stage at `{HOLD_CORNER}` (ns, LEF / SPEF):", ""]
        for stage in STAGES:
            h_l = hold["lef"][stage]["hold"]
            h_s = hold["spef"][stage]["hold"]
            if not h_l or not h_s:
                lines.append(f"- `{stage}`: no path.")
                continue
            lines.append(f"- `{stage}`: {h_l['slack']:+.4f} / {h_s['slack']:+.4f}; SPEF path `{h_s['start']}` -> `{h_s['end']}`: {cells_text(h_s['cells'])}.")
        lines.append("")
    lines += repair_section()
    return "\n".join(lines) + "\n"


def stage_table(base, runs, stages_list, title):
    """Per-stage worst setup slack with the SPEF at the slow corners, one row per run."""
    lines = [
        title, "",
        "| run | " + " | ".join(f"`{c}` `{st}`" for c in SETUP_CORNERS for st in stages_list)
        + " | min hold, 15 corners |",
        "|---|" + "---:|" * (2 * len(stages_list) + 1),
    ]
    for run in runs:
        spef = corners(load(base / f"reports/{run}/sta-spef.report.json"))
        parsed = {corner: parse_stages(base / f"reports/{run}/anatomy/stages-{corner}-spef.txt")
                  for corner in SETUP_CORNERS}
        row = [f"`{run}`"]
        for corner in SETUP_CORNERS:
            for st in stages_list:
                a = parsed[corner][st]
                v = len(a["endpoints"])
                row.append(fmt(a["setup"]["slack"] if a["setup"] else None) + (f" ({v})" if v else ""))
        row.append(f"{min(c['worst_hold_slack_ns'] for c in spef.values()):+.4f}")
        lines.append("| " + " | ".join(row) + " |")
    lines += ["", "Slack in ns with the SPEF; `(n)` is the number of endpoints of that stage with setup slack <= 0 "
              "(`reports/<run>/anatomy/stages-<corner>-spef.txt`).", ""]
    return lines


def selected_timing(directory):
    lef = corners(load(directory / "sta-lef-only.report.json"))
    spef = corners(load(directory / "sta-spef.report.json"))
    lines = [
        f"### Selected repair timing (`{directory.name}`)", "",
        "Both 20 ns STA reports use the same routed DEF. Whole-tile slacks are in ns.", "",
        "| corner | setup LEF | hold LEF | setup SPEF | hold SPEF |",
        "|---|---:|---:|---:|---:|",
    ]
    stages = {}
    for corner in GRADED_CORNERS:
        stages[corner] = parse_stages(directory / f"anatomy/stages-{corner}-spef.txt")
        l, s = lef[corner], spef[corner]
        lines.append(f"| `{corner}` | {l['worst_slack_ns']:+.5f} | {l['worst_hold_slack_ns']:+.5f} "
                     f"| {s['worst_slack_ns']:+.5f} | {s['worst_hold_slack_ns']:+.5f} |")
    lines += [
        "", "Each minimum below is taken across all 15 SPEF stage reports. "
        "The registered LUT and its configuration paths are reported separately.", "",
        "| stage | worst setup (ns) | setup corner and path | worst hold (ns) | hold corner and path |",
        "|---|---:|---|---:|---|",
    ]
    for stage in STAGES:
        row = [f"`{stage}`"]
        for check in ("setup", "hold"):
            paths = [(corner, report[stage][check]) for corner, report in stages.items()
                     if report[stage][check] is not None]
            if paths:
                corner, path = min(paths, key=lambda item: item[1]["slack"])
                row.extend([f"{path['slack']:+.6f}", f"`{corner}` · `{path['start']}` → `{path['end']}`"])
            else:
                row.extend(["no path", "—"])
        lines.append("| " + " | ".join(row) + " |")
    return lines + [""]


def repair_section():
    if not REPAIR:
        return []
    lines = [
        "## Repair attempts of the output stage (issue #373)", "",
        "Every attempt is the two-stage tile of this record re-routed on the committed core (190 x 27 sites, "
        "11261.4 um2) with the committed pin constraints and the `v5` flow; only the settings in the request "
        "differ (`requests/par-<run>.request.json`). The graded STA is unchanged: 20 ns on `clk`, I/O delays 0, "
        "ideal clock, all 15 corners, no exclusion. The repair period is the P&R request's own clock period, the "
        "target `repair_timing` sizes against; it is not the graded period.", "",
        "| run | settings | core (um2) | die (um2) | utilization | route DRC | antenna | unrouted | GR overflow | detailed route | SPEF nets annotated |",
        "|---|---|---:|---:|---:|---:|---:|---:|---:|---|---|",
    ]
    for run in REPAIR:
        par = load(HERE / f"reports/{run}/par.json")
        sta = corners(load(HERE / f"reports/{run}/sta-spef.report.json"))
        ann = next(iter(sta.values()))["spef_annotation"]
        dr = par["congestion"]["detailed_route"]
        lines.append(
            f"| `{run}` | {settings(HERE, run)} | {par['core_area_um2']:.1f} | {par['die_area_um2']:.1f} | "
            f"{par['utilization_pct']:.2f} % | {par['route_drc_violation_count']} | {par['antenna_violation_count']} | "
            f"{par['congestion']['completeness']['unrouted_net_count']} | {par['congestion']['global_route']['total_overflow']} | "
            f"{dr['iteration_count']} iterations, {dr['first_iteration_drc_violation_count']} -> 0, converged={dr['converged']} | "
            f"{ann['design_nets_annotated']} of {ann['design_nets_total']} ({ann['design_nets_total'] - ann['design_nets_annotated']} without; "
            f"{ann['unannotated_driver_count']} unannotated drivers, {ann['reader_warning_count']} reader warnings) |"
        )
    lines += [""]
    all_runs = ("7t-190x27",) + REPAIR
    lines += stage_table(HERE, all_runs, tuple(st for st in STAGES if st != "stage1-loop"),
                         "### Worst setup slack per stage, with the SPEF")
    lines += ["", "The first row is the issue #346 baseline (`7t-190x27`, seed 1, repair period 20 ns), for comparison.", ""]
    lines += selected_timing(HERE / "reports" / SELECTED)
    lines += ["### The Step B gate", "",
              "The gate of issue #373: with the SPEF, nonnegative setup on every non-LUT path "
              f"({', '.join(f'`{s}`' for s in NON_LUT)}) and nonnegative hold across all 15 corners, the LUT stage "
              f"({', '.join(f'`{s}`' for s in LUT_STAGES)}) alone failing setup at `{STEPB_GATE_CORNER}`. Checked on "
              "both graded runs (LEF-only and SPEF). At corners with setup violations, the distinct endpoints "
              "in the stage reports must account for the whole-tile count.", ""]
    for run in all_runs:
        met, unmet = gate(HERE, run)
        spef = corners(load(HERE / f"reports/{run}/sta-spef.report.json"))
        lut = parse_stages(HERE / f"reports/{run}/anatomy/stages-{STEPB_GATE_CORNER}-spef.txt")["lut"]
        verdict = "met" if met else "not met"
        detail = "" if met else "; ".join(unmet[:4]) + (" ..." if len(unmet) > 4 else "")
        lines.append(
            f"- `{run}` ({settings(HERE, run)}): **{verdict}**. LUT stage at `{STEPB_GATE_CORNER}` SPEF "
            f"{fmt(lut['setup']['slack'])} ns on {len(lut['endpoints'])} endpoints; whole tile SPEF "
            f"{fmt(spef[STEPB_GATE_CORNER]['worst_slack_ns'])} ns, {spef[STEPB_GATE_CORNER]['setup_violation_count']} "
            f"violating endpoints, worst hold {min(c['worst_hold_slack_ns'] for c in spef.values()):+.4f} ns"
            + (f". Unmet: {detail}" if detail else "") + "."
        )
    lines.append("")
    return lines


def main():
    text = render()
    if "--check" in sys.argv:
        current = OUT.read_text() if OUT.exists() else ""
        if current != text:
            print(f"ERROR: {OUT.relative_to(MEAS.parent)} is stale; regenerate with {Path(__file__).name}", file=sys.stderr)
            return 1
        print(f"{OUT.name} is current")
        return 0
    OUT.write_text(text)
    print(f"wrote {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
