#!/usr/bin/env python3
"""Render (or check) the ADR-0007 Step A summary from the committed reports.

    python3 -I measurements/item5-stepa/summarize.py           # write summary.md
    python3 -I measurements/item5-stepa/summarize.py --check   # fail if stale

Reads only the committed records under measurements/ (never the scratch tree
they were produced in), writes summary.md beside this script and, with the
same records, ../item5-stepb/summary.md for the three-stage Step B tile
(issue #373):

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
  - the Step B run per corner and per stage (the LUT stage split at the
    mid-level register), beside the committed baseline and the Step A run.
"""
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
MEAS = HERE.parent
OUT = HERE / "summary.md"
RUNS = ("7t-190x27", "9t-205x25")
# the Step A repair attempts (issue #373): every 7t-190x27-* run with a
# completed place-and-route record
REPAIR = tuple(sorted(
    d.name for d in (HERE / "reports").glob("7t-190x27-*")
    if (d / "sta-spef.report.json").exists() and (HERE / f"requests/par-{d.name}.request.json").exists()
))
STEPB = MEAS / "item5-stepb"
STEPB_RUNS = tuple(sorted(
    d.name for d in (STEPB / "reports").glob("7tb-*") if (d / "sta-spef.report.json").exists()
)) if (STEPB / "reports").exists() else ()
STEPB_STAGES = ("stage1-port", "stage1-loop", "lut1", "lut1-cfg", "lut2", "lut2-cfg", "output", "track-hop")
STEPB_STAGE_DOC = {
    "stage1-port": "input stage: port or cfg -> u_sm input mux -> input register",
    "stage1-loop": "BEL output register -> u_sm input mux -> input register (no such path in the tile)",
    "lut1": "LUT stage 1: input register -> LUT4 mux level 1 -> mid-level register",
    "lut1-cfg": "LUT stage 1 from cfg: LUT-init port -> LUT4 mux level 1 -> mid-level register",
    "lut2": "LUT stage 2: mid-level register -> LUT4 mux level 2, enable / reset network -> BEL output register",
    "lut2-cfg": "LUT stage 2 from cfg: LUT-init port -> LUT4 mux level 2 -> BEL output register",
    "output": "output stage: BEL output register -> u_sm output mux -> output port",
    "track-hop": "track-to-track hop: input port -> u_sm output mux -> output port",
}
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


def parse_stages(path):
    """Worst setup (slack, arrival, cells), violating endpoints and worst hold per stage."""
    txt = Path(path).read_text()
    out = {}
    for block in re.split(r"===KLT_STAGE_BEGIN ", txt)[1:]:
        name = block.split("===")[0]
        body = block.split("===KLT_STAGE_END")[0]
        setup, viol, hold = re.split(r"^--- ", body, flags=re.M)[0:3]

        def worst(section):
            slacks = re.findall(r"^\s+(-?[\d.]+)\s+slack \((MET|VIOLATED)\)", section, re.M)
            if not slacks:
                return None
            start = re.search(r"^Startpoint: (.*)$", section, re.M)
            end = re.search(r"^Endpoint: (.*)$", section, re.M)
            arrival = re.findall(r"^ {4,}([\d.]+)\s+data arrival time", section, re.M)
            cells = re.findall(r"^\s+([\d.]+)\s+[\d.]+ [\^v] (\S+) \((\S+)\)", section, re.M)
            return {
                "slack": float(slacks[-1][0]),
                "met": slacks[-1][1] == "MET",
                "start": start.group(1).split(" (")[0].strip() if start else "",
                "end": end.group(1).split(" (")[0].strip() if end else "",
                "arrival": float(arrival[0]) if arrival else None,
                "cells": [(float(d), p, c.split("__")[-1]) for d, p, c in cells],
            }

        out[name] = {
            "setup": worst(setup),
            "violating": sum(1 for line in viol.splitlines() if "VIOLATED" in line and "(" in line),
            "hold": worst(hold),
        }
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


def gate(base, run, stages_list):
    """The issue #373 Step B gate on one run: (met, [unmet conditions]).

    Nonnegative setup on every non-LUT path and nonnegative hold at all 15
    corners, on both graded runs, with the LUT stage alone failing setup at
    `STEPB_GATE_CORNER`. A corner whose whole-tile report counts no setup
    violation has none in any stage; one that counts some is read from its
    per-stage report (missing: the gate cannot be shown met there).
    """
    spef = corners(load(base / f"reports/{run}/sta-spef.report.json"))
    lef = corners(load(base / f"reports/{run}/sta-lef-only.report.json"))
    unmet = []
    for corner, c in spef.items():
        if c["worst_hold_slack_ns"] < 0:
            unmet.append(f"hold {c['worst_hold_slack_ns']:+.3f} ns at `{corner}`")
        if c["timing_status"] != "constrained":
            unmet.append(f"`{corner}` not constrained")
    lut_fails = False
    for corner in spef:
        for mode, reps in (("lef", lef), ("spef", spef)):
            n = reps[corner]["setup_violation_count"]
            if n == 0:
                continue
            path = base / f"reports/{run}/anatomy/stages-{corner}-{mode}.txt"
            if not path.exists():
                unmet.append(f"{n} violating endpoint(s) at `{corner}` ({mode}) and no per-stage report to attribute them")
                continue
            st = parse_stages(path)
            lut_v = sum(st[stage]["violating"] for stage in LUT_STAGES)
            if corner == STEPB_GATE_CORNER and lut_v:
                lut_fails = True
            for stage in stages_list:
                v = st[stage]["violating"]
                if v:
                    unmet.append(f"`{stage}` {v} violating endpoint(s) at `{corner}` ({mode})")
    if not lut_fails:
        unmet.append(f"the LUT stage does not fail at `{STEPB_GATE_CORNER}` (nothing for Step B to fix)")
    return (not unmet), unmet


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
                f"{a_l['violating']} / {a_s['violating']} | {fmt(b_l['setup']['slack'] if b_l['setup'] else None)} | "
                f"{fmt(b_s['setup']['slack'] if b_s['setup'] else None)} | {b_l['violating']} / {b_s['violating']} |"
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
        parsed = {(corner, mode): parse_stages(base / f"reports/{run}/anatomy/stages-{corner}-{mode}.txt")
                  for corner in SETUP_CORNERS for mode in ("lef", "spef")}
        row = [f"`{run}`"]
        for corner in SETUP_CORNERS:
            for st in stages_list:
                a = parsed[(corner, "spef")][st]
                v = a["violating"]
                row.append(fmt(a["setup"]["slack"] if a["setup"] else None) + (f" ({v})" if v else ""))
        row.append(f"{min(c['worst_hold_slack_ns'] for c in spef.values()):+.4f}")
        lines.append("| " + " | ".join(row) + " |")
    lines += ["", "Slack in ns with the SPEF; `(n)` is the number of endpoints of that stage with setup slack <= 0 "
              "(`reports/<run>/anatomy/stages-<corner>-spef.txt`).", ""]
    return lines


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
    lines += ["### The Step B gate", "",
              "The gate of issue #373: with the SPEF, nonnegative setup on every non-LUT path "
              f"({', '.join(f'`{s}`' for s in NON_LUT)}) and nonnegative hold across all 15 corners, the LUT stage "
              f"({', '.join(f'`{s}`' for s in LUT_STAGES)}) alone failing setup at `{STEPB_GATE_CORNER}`. Checked on "
              "both graded runs (LEF-only and SPEF), every corner, every stage's violating-endpoint list.", ""]
    for run in all_runs:
        met, unmet = gate(HERE, run, NON_LUT)
        spef = corners(load(HERE / f"reports/{run}/sta-spef.report.json"))
        lut = parse_stages(HERE / f"reports/{run}/anatomy/stages-{STEPB_GATE_CORNER}-spef.txt")["lut"]
        verdict = "met" if met else "not met"
        detail = "" if met else "; ".join(unmet[:4]) + (" ..." if len(unmet) > 4 else "")
        lines.append(
            f"- `{run}` ({settings(HERE, run)}): **{verdict}**. LUT stage at `{STEPB_GATE_CORNER}` SPEF "
            f"{fmt(lut['setup']['slack'])} ns on {lut['violating']} endpoints; whole tile SPEF "
            f"{fmt(spef[STEPB_GATE_CORNER]['worst_slack_ns'])} ns, {spef[STEPB_GATE_CORNER]['setup_violation_count']} "
            f"violating endpoints, worst hold {min(c['worst_hold_slack_ns'] for c in spef.values()):+.4f} ns"
            + (f". Unmet: {detail}" if detail else "") + "."
        )
    lines.append("")
    return lines


def render_stepb():
    if not STEPB_RUNS:
        return None
    lines = [
        "# ADR-0007 Step B summary (issue #373)", "",
        "Generated by `measurements/item5-stepa/summarize.py` from the committed reports;",
        "`--check` fails when this file is stale. Every number is read from a record;", "nothing here is typed by hand.", "",
        "## Runs", "",
        "| run | library | core (um2) | die (um2) | synth cell area (um2) | utilization | route DRC | antenna | unrouted | GR overflow | detailed route | SPEF nets annotated |",
        "|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|",
    ]
    for run in STEPB_RUNS:
        lib = run.split("-")[0]
        synth = load(STEPB / f"reports/{lib}/synth.json")
        par = load(STEPB / f"reports/{run}/par.json")
        sta = corners(load(STEPB / f"reports/{run}/sta-spef.report.json"))
        ann = next(iter(sta.values()))["spef_annotation"]
        dr = par["congestion"]["detailed_route"]
        nc, nr = run.split("-")[1].split("x")
        lines.append(
            f"| `{run}` ({nc} x {nr} sites) | `{LIB[lib.rstrip('b')]}:{lib}` | {par['core_area_um2']:.1f} | {par['die_area_um2']:.1f} | "
            f"{synth['area_um2']:.2f} | {par['utilization_pct']:.2f} % | {par['route_drc_violation_count']} | "
            f"{par['antenna_violation_count']} | {par['congestion']['completeness']['unrouted_net_count']} | "
            f"{par['congestion']['global_route']['total_overflow']} | "
            f"{dr['iteration_count']} iterations, {dr['first_iteration_drc_violation_count']} -> 0, converged={dr['converged']} | "
            f"{ann['design_nets_annotated']} of {ann['design_nets_total']} ({ann['design_nets_total'] - ann['design_nets_annotated']} without) |"
        )
    synth = load(STEPB / "reports/7tb/synth.json")
    stepa = load(HERE / "reports/7t/synth.json")
    lines += [
        "",
        f"Synthesis (stepb: {synth['instance_count']} cells, "
        f"{sum(v for k, v in synth['instance_counts_by_type'].items() if 'dff' in k)} flip-flops, {synth['area_um2']:.2f} um2; "
        f"Step A: {stepa['instance_count']} cells, {stepa['area_um2']:.2f} um2): the {synth['area_um2'] - stepa['area_um2']:.2f} um2 "
        f"are the mid-level registers -- per BEL four level-1 results, two select bits, the enable and the reset -- "
        f"at {100 * synth['area_um2'] / 11261.4:.1f} % of the committed core before any repair (Step A: {100 * stepa['area_um2'] / 11261.4:.1f} %).",
        "",
    ]
    for run in STEPB_RUNS:
        base_lef = corners(load(BASE["7t-190x27"][0]))
        base_spef = corners(load(BASE["7t-190x27"][1]))
        lef = corners(load(STEPB / f"reports/{run}/sta-lef-only.report.json"))
        spef = corners(load(STEPB / f"reports/{run}/sta-spef.report.json"))
        lines += [
            f"## Per corner: `{run}` next to the committed baseline", "",
            f"Baseline: `{BASE_NAME['7t-190x27']}` (unpipelined committed tile, same library, same pre-registered "
            "constraints: 20 ns on `clk`, I/O delays 0, ideal clock, all 15 corners, no exclusion). Slack in ns.", "",
            "| corner | baseline setup LEF | Step B setup LEF | baseline setup SPEF | Step B setup SPEF | Step B hold LEF | Step B hold SPEF | Step B setup-violating endpoints LEF / SPEF | Step B worst setup path (SPEF) |",
            "|---|---:|---:|---:|---:|---:|---:|---:|---|",
        ]
        for corner in lef:
            b_l, b_s, l, c = base_lef[corner], base_spef[corner], lef[corner], spef[corner]
            w = c["worst_setup_path"]
            path = f"{w['startpoint']} -> {w['endpoint']}" if w["status"] == "ok" else w["status"]
            lines.append(
                f"| `{corner}` | {fmt(b_l['worst_slack_ns'])} | {fmt(l['worst_slack_ns'])} | {fmt(b_s['worst_slack_ns'])} | "
                f"{fmt(c['worst_slack_ns'])} | {fmt(l['worst_hold_slack_ns'], 4)} | {fmt(c['worst_hold_slack_ns'], 4)} | "
                f"{l['setup_violation_count']} / {c['setup_violation_count']} | `{path}` ({w['check_type']}) |"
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
    for run in STEPB_RUNS:
        lines += [f"## Per stage: `{run}`", ""]
        lines += [f"- `{st}`: {STEPB_STAGE_DOC[st]}." for st in STEPB_STAGES]
        lines += ["", "Worst setup slack per stage in ns at the slow corners, LEF-only and with the SPEF "
                  "(`reports/<run>/anatomy/stages-<corner>-{{lef,spef}}.txt`); the stage-by-stage cell delays "
                  "of the worst SPEF path at `ss_125C_1v62` follow in ns.", "",
                  "| stage | `ss_125C_1v62` LEF | `ss_125C_1v62` SPEF | violating endpoints | `ss_n40C_1v62` LEF | `ss_n40C_1v62` SPEF | violating endpoints |",
                  "|---|---:|---:|---:|---:|---:|---:|"]
        parsed = {(corner, mode): parse_stages(STEPB / f"reports/{run}/anatomy/stages-{corner}-{mode}.txt")
                  for corner in SETUP_CORNERS for mode in ("lef", "spef")}
        for stage in STEPB_STAGES:
            a_l = parsed[("ss_125C_1v62", "lef")][stage]
            a_s = parsed[("ss_125C_1v62", "spef")][stage]
            b_l = parsed[("ss_n40C_1v62", "lef")][stage]
            b_s = parsed[("ss_n40C_1v62", "spef")][stage]
            lines.append(
                f"| `{stage}` | {fmt(a_l['setup']['slack'] if a_l['setup'] else None)} | {fmt(a_s['setup']['slack'] if a_s['setup'] else None)} | "
                f"{a_l['violating']} / {a_s['violating']} | {fmt(b_l['setup']['slack'] if b_l['setup'] else None)} | "
                f"{fmt(b_s['setup']['slack'] if b_s['setup'] else None)} | {b_l['violating']} / {b_s['violating']} |"
            )
        for corner in SETUP_CORNERS:
            lines += ["", f"Worst SPEF path at `{corner}`, stage by stage:", ""]
            for stage in STEPB_STAGES:
                st = parsed[(corner, "spef")][stage]["setup"]
                if not st:
                    lines.append(f"- `{stage}`: no path.")
                    continue
                lines.append(
                    f"- `{stage}`: `{st['start']}` -> `{st['end']}`, arrival {st['arrival']:.3f} ns, slack {st['slack']:+.3f} ns: "
                    f"{cells_text(st['cells'])}."
                )
        hold = {mode: parse_stages(STEPB / f"reports/{run}/anatomy/stages-{HOLD_CORNER}-{mode}.txt") for mode in ("lef", "spef")}
        lines += ["", f"Worst hold slack per stage at `{HOLD_CORNER}` (ns, LEF / SPEF):", ""]
        for stage in STEPB_STAGES:
            h_l = hold["lef"][stage]["hold"]
            h_s = hold["spef"][stage]["hold"]
            if not h_l or not h_s:
                lines.append(f"- `{stage}`: no path.")
                continue
            lines.append(f"- `{stage}`: {h_l['slack']:+.4f} / {h_s['slack']:+.4f}; SPEF path `{h_s['start']}` -> `{h_s['end']}`: {cells_text(h_s['cells'])}.")
        lines.append("")
    return "\n".join(lines) + "\n"


def main():
    outputs = [(OUT, render())]
    stepb = render_stepb()
    if stepb is not None:
        outputs.append((STEPB / "summary.md", stepb))
    if "--check" in sys.argv:
        stale = False
        for out, text in outputs:
            current = out.read_text() if out.exists() else ""
            if current != text:
                print(f"ERROR: {out.relative_to(MEAS.parent)} is stale; regenerate with {Path(__file__).name}", file=sys.stderr)
                stale = True
            else:
                print(f"{out.relative_to(MEAS.parent)} is current")
        return 1 if stale else 0
    for out, text in outputs:
        out.write_text(text)
        print(f"wrote {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
