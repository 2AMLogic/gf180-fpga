#!/usr/bin/env python3
"""Verify and summarize the ADR-0007 control routes and 9-track repair trials."""
import argparse
import gzip
import hashlib
import json
import math
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
STEPA = HERE.parent / "item5-stepa"
sys.path.insert(0, str(STEPA))
import summarize as stepa

sys.path.insert(0, str(HERE.parent))
from check_spef_annotation import check_static, sha256_file

BASELINES = ((STEPA, "9t-380-control"), (STEPA, "9t-380-nodly"),
             (HERE, "7t-212x30"), (HERE, "9t-228x28"))
B_STAGES = ("stage1-port", "stage1-loop", "lut-level1", "lut-cfg", "mid-align",
            "lut-level2", "bel-ce", "bel-sr", "bel-feedback", "output", "track-hop")
MODES = (("lef", "sta-lef-only.report.json"), ("spef", "sta-spef.report.json"))
GRADED = stepa.load(HERE.parent / "item5-24um/sta-lef-only.request.json")
CORNERS = GRADED["pdk"]["corners"]
SLOW = ("ss_125C_1v62", "ss_n40C_1v62")
EXCLUSION = ["gf180mcu_fd_sc_mcu9t5v0__dly*"]
LAUNCH2 = "../work/9t/logic_tile_routed_3stage_launch2.v"
TRIALS = {
    "9t-388-hold025": {"constraints": {"hold_margin_ns": 0.25}},
    "9t-388-nobuf1": {"library": {"dont_use": [*EXCLUSION, "gf180mcu_fd_sc_mcu9t5v0__buf_1"]}},
    "9t-388-launch2": {"netlist": LAUNCH2},
    "9t-388-setup2": {"constraints": {"setup_margin_ns": 2}},
    "9t-388-setup05": {"constraints": {"setup_margin_ns": 0.5}},
}
OPENROAD = "26Q3-1510-g6cb3f2b704"
PDK_VERSION = "open_pdks " + stepa.load(HERE.parents[1] / "flow/pdk.json")["open_pdks_revision"]


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check_pin(record):
    p = record["provenance"]
    require((p["klt_version"], p["klayout_version"]) == ("0.10.14", "0.30.14"),
            "wrong klt / KLayout pair")
    require((p["pdk"]["name"], p["pdk"]["version"]) == ("gf180mcuD", PDK_VERSION), "wrong PDK")


def check_trial_request(run):
    reqs = HERE / "requests"
    expected = stepa.load(reqs / "par-9t-228x28.request.json")
    for key, change in TRIALS[run].items():
        if isinstance(change, dict):
            expected[key].update(change)
        else:
            expected[key] = change
    require(stepa.load(reqs / f"par-{run}.request.json") == expected,
            "trial differs from its declared changes to the 9t-228x28 control")


def check_launch_sizing(mapped, sized):
    """Reconstruct the eight master substitutions from their Q connections."""
    expected = mapped.read_text()
    for bit in (0, 1, 4, 5, 8, 9, 12, 13):
        cell = rf"(gf180mcu_fd_sc_mcu9t5v0__dffq_)1(\s+\w+\s*\([^;]*?\.Q\(lut_in_q\[{bit}\]\))"
        expected, count = re.subn(cell, r"\g<1>2\2", expected)
        require(count == 1, f"expected one launch flop for lut_in_q[{bit}]")
    require(sized.read_text() == expected, "launch sizing changed other cells or connectivity")


def verify_corner(corner, stages, net_count, mode):
    require(corner["timing_status"] == "constrained"
            and corner["constraint_completeness"]["status"] == "complete", "incomplete constraints")
    for kind, key, tns_key in (("setup", "worst_slack_ns", "total_negative_slack_ns"),
                               ("hold", "worst_hold_slack_ns", "total_negative_hold_slack_ns")):
        paths = [s[kind] for s in stages.values() if s[kind]]
        # klt prints up to six significant figures, OpenSTA prints six decimal places.
        require(math.isclose(min(p["slack"] for p in paths), corner[key], abs_tol=0.0001),
                f"stage {kind} minimum disagrees with whole-tile STA")
        count = corner[kind + "_violation_count"]
        require(type(count) is int and count >= 0
                and (min(p["slack"] for p in paths) < 0) == (count > 0) == (corner[key] < 0),
                f"inconsistent {kind} violation count")
        tns = corner[tns_key]
        require(math.isfinite(tns) and (tns < 0 if count else tns == 0), f"inconsistent {kind} TNS")
    endpoints = set().union(*(s["endpoints"] for s in stages.values()))
    require(len(endpoints) == corner["setup_violation_count"], "unaccounted setup endpoints")
    if mode == "spef":
        a = corner["spef_annotation"]
        require(a["annotation_complete"] and a["reader_warning_count"] == 0
                and a["design_nets_annotated"] == a["design_nets_total"] == net_count
                and a["nets_annotated"] == a["nets_total"] == net_count
                and a["partially_unannotated_driver_count"] == 0
                and a["unannotated_driver_count"] == a["floating_driver_count"],
                "incomplete extracted parasitics")


def read_run(base, run):
    is_b = base == HERE
    lib = run[:2]
    top = "logic_tile_routed_3stage" if is_b else "logic_tile_routed_2stage"
    reports = base / "reports" / run
    work = base / "work" / run
    reqs = base / "requests"
    par = stepa.load(reports / "par.json")
    req = stepa.load(reqs / f"par-{run}.request.json")
    check_pin(par)
    require(par["engine_version"] == OPENROAD and par["stage_reached"] == "route"
            and par["provenance"]["deck"]["name"] == f"{stepa.LIB[lib]}__{req['pdk']['corner']}",
            "wrong P&R engine, stage or repair corner")
    coverage = par["lef_rule_coverage"]
    require(coverage["known"] and not coverage["nothing_checked"] and not coverage["unknown"],
            "unknown router rule coverage")
    skipped = coverage["skipped_rules"]
    require((par["status"] == "ok" and not skipped) or (par["status"] == "ok_partial" and skipped
            and all(rule["property"] == "LEF58_EOLENCLOSURE" for rule in skipped)), "incomplete P&R")
    require(par["route_drc_violation_count"] == par["antenna_violation_count"]
            == par["congestion"]["completeness"]["unrouted_net_count"] == 0, "unclean route")
    require(req.get("seed") == par["seed"], "P&R request seed differs from the routed report")
    constraints = req["constraints"]
    clock_roots = [(clock["port"], clock["period_ns"]) for clock in par["clock_roots"]]
    require(constraints.get("clocks") is None
            and clock_roots == [(constraints.get("clock_port"), constraints.get("clock_period_ns"))],
            "P&R request clock_period_ns or clock_port differs from the routed clock")
    # klt reports an omitted margin as null, meaning OpenROAD's default.
    for field in ("setup_margin_ns", "hold_margin_ns"):
        require(constraints.get(field) == par["timing_repair"][field],
                f"P&R request {field} differs from the routed report")
    synth = stepa.load(base / "reports" / lib / "synth.json")
    mapped = base / "work" / lib / f"{top}_synth.v"
    route_input = reqs / req["netlist"]
    require(sha256_file(mapped) == "sha256:" + synth["netlist_sha256"], "wrong synthesis netlist")
    if run == "9t-388-launch2":
        check_launch_sizing(mapped, route_input)
    else:
        require(route_input.resolve() == mapped.resolve(), "unexpected P&R netlist")
    require(sha256_file(route_input) == par["provenance"]["input"]["content_hash"], "wrong P&R input")
    if is_b:
        check_pin(synth)
        sources = stepa.load(reqs / f"synth-{lib}.request.json")["sources"]
        # klt's ordered_content_hash binds this mapped design to the RTL bytes.
        ordered = "klt-ordered-sources-v1:" + "".join(
            hashlib.sha256((reqs / src).read_bytes()).hexdigest() for src in sources)
        require(synth["provenance"]["input"]["ordered_content_hash"]
                == "sha256:" + hashlib.sha256(ordered.encode()).hexdigest(), "synthesis RTL drift")
    # Match instantiated library masters in OpenROAD's flat structural Verilog.
    routed = (work / f"{top}.v").read_text()
    masters = re.findall(r"^\s*(gf180mcu_fd_sc_\w+__\w+)\s+\S+\s*\(", routed, re.M)
    require(masters and re.search(rf"^module {top}\s*\(", routed, re.M), "missing routed netlist")
    delay_count = sum("__dly" in m for m in masters)
    if run in ("9t-380-nodly", "9t-228x28") or run in TRIALS:
        exclusions = req["library"]["dont_use"]
        expected_exclusions = TRIALS.get(run, {}).get("library", {}).get("dont_use", EXCLUSION)
        require(exclusions == expected_exclusions == par["cell_exclusions"]["requested"]
                and par["cell_exclusions"]["validated"] and delay_count == 0,
                "routed design did not exclude delay masters")
    if base == STEPA:
        control = stepa.load(reqs / "par-9t-205x25.request.json")
        if run == "9t-380-nodly":
            control["library"]["dont_use"] = EXCLUSION
        require(req == control, "changed another variable in the hold-repair comparison")

    layout = work / f"{top}.def"
    spef = reports / f"{top}.spef"
    spef_hash = sha256_file(spef)
    def_delays = re.findall(r"^ +- \S+ gf180mcu_fd_sc_\w+__dly\w+ ", layout.read_text(), re.M)
    require(delay_count == len(def_delays), "delay cell count differs between routed Verilog and DEF")
    failures, annotation = check_static(layout, spef)
    require(not failures, ", ".join(failures))
    with gzip.open(reports / "extract.report.json.gz", "rt") as f:
        extract = json.load(f)
    check_pin(extract)
    require(extract["status"] == "extracted" and extract["top"] == top
            and extract["def_pin_promotion"]["promoted"] == annotation["def_pins"]
            and not extract["def_pin_promotion"]["unmatched"], "incomplete DEF pin extraction")
    require(extract.get("spef_content_hash") == spef_hash,
            "extraction report SPEF digest differs from the committed SPEF")
    require(extract["parasitics"].get("report_shape") == "slim",
            "extraction report must use the slim parasitics shape")

    def_hash = sha256_file(layout)
    stages_expected = B_STAGES if is_b else stepa.STAGES
    results = {}
    stages = {}
    for mode, filename in MODES:
        doc = stepa.load(reports / filename)
        check_pin(doc)
        request = stepa.load(reqs / f"sta-{run}{'-spef' if mode == 'spef' else ''}.request.json")
        expected = {**GRADED, "hdl_toplevel": top, "def": f"../work/{run}/{top}.def",
                    "pdk": {**GRADED["pdk"], "cell_library": stepa.LIB[lib]}}
        if mode == "spef":
            expected["spef"] = f"../reports/{run}/{top}.spef"
        digest = hashlib.sha256(json.dumps(request, sort_keys=True, separators=(",", ":")).encode()).hexdigest()
        require(request == expected and doc["provenance"]["request_sha256"] == digest
                and doc["provenance"]["input"]["content_hash"] == def_hash
                and doc.get("spef_content_hash") == (spef_hash if mode == "spef" else None)
                and doc["status"] == "ok" and doc["clock_mode"] == "ideal" and doc["engine_version"] == OPENROAD
                and doc["clock_targets"]["clocks"] == [{"port": "clk", "period_ns": 20}]
                and doc["io_constraints"]["input_delay_ns"] == doc["io_constraints"]["output_delay_ns"] == 0,
                f"{mode}: wrong STA inputs, clock or constraints")
        results[mode] = stepa.corners(doc)
        require(len(doc["corners"]) == len(CORNERS) and results[mode].keys() == set(CORNERS),
                f"{mode}: expected 15 distinct corners")
        stages[mode] = {}
        for c in CORNERS:
            paths = stepa.parse_stages(reports / "anatomy" / f"stages-{c}-{mode}.txt", stages_expected)
            try:
                verify_corner(results[mode][c], paths, annotation["def_nets"], mode)
            except ValueError as e:
                raise ValueError(f"{c} ({mode}): {e}") from e
            stages[mode][c] = paths
    return par, results, stages, stages_expected, annotation, delay_count


def table(headers, rows):
    return ["| " + " | ".join(map(str, row)) + " |" for row in (headers, ["---"]*len(headers), *rows)]


def failed_setup_trial(run):
    directory = HERE / "reports" / run
    error = stepa.load(directory / "par.json")["error"]
    diagnostic = "[ERROR RSZ-0060] Max buffer count reached."
    require(error["command"] == "place-and-route"
            and error["message"].startswith(f"openroad 'cts' stage failed: {diagnostic}")
            and diagnostic in (directory / "cts.txt").read_text().splitlines(),
            "missing CTS buffer-limit diagnostic")
    return [f"## {run}", "", f"[P&R request](requests/par-{run}.request.json) · "
            f"[Error report](reports/{run}/par.json) · [CTS log](reports/{run}/cts.txt)", "",
            f"Stopped at CTS before routing or STA. OpenROAD reported `{diagnostic}`", ""]


def render():
    requests = {p.name for p in (HERE / "requests").glob("par-9t-388-*.request.json")}
    require(requests == {f"par-{run}.request.json" for run in TRIALS}, "repair trial inventory differs")
    overview = []
    lines = []
    for base, run in BASELINES + tuple((HERE, trial) for trial in TRIALS):
        try:
            if run in TRIALS:
                check_trial_request(run)
            if run == "9t-388-setup2":
                lines += failed_setup_trial(run)
                overview.append([f"[{run}](#{run})", "CTS failed", "—", "—", "—", "—"])
                continue
            par, sta, stages, names, ann, delays = read_run(base, run)
        except (ValueError, KeyError, OSError) as e:
            raise ValueError(f"{run}: {e}") from e
        rel = "" if base == HERE else "../item5-stepa/"
        dr = f"{rel}reports/{run}"
        lines += [f"## {run}", "", f"[P&R request]({rel}requests/par-{run}.request.json) · "
                  f"[Route]({dr}/par.json) · [LEF STA]({dr}/sta-lef-only.report.json) · "
                  f"[SPEF STA]({dr}/sta-spef.report.json) · [Stage paths]({dr}/anatomy)", "",
                  f"Core {par['core_area_um2']:.2f} µm², die {par['die_area_um2']:.2f} µm², "
                  f"utilization {par['utilization_pct']:.2f}%. Route DRC, antenna violations and unrouted nets "
                  f"are all zero. The routed netlist has {delays} delay cells.", ""]
        skipped = par["lef_rule_coverage"]["skipped_rules"]
        if skipped:
            layers = ", ".join(rule["layer"] for rule in skipped)
            lines += [f"OpenROAD skipped `LEF58_EOLENCLOSURE` on {layers}.", ""]
        floating = {p for c in sta["spef"].values() for p in c["spef_annotation"]["floating_driver_sample"]}
        lines += [f"All {ann['def_nets']} design nets carry extracted capacitance, all {ann['def_pins']} pins "
                  "match the SPEF ports, and every corner has zero reader warnings. "
                  + ("Floating clock-load outputs are " + ", ".join(f"`{p}`" for p in sorted(floating)) + "." if floating else
                     "All driver pins are annotated."), ""]
        if base == STEPA:
            gate, reasons = stepa.gate(base, run)
            lines += ["**Step B gate met.**" if gate else "**Step B gate unmet.** " + " · ".join(reasons), ""]
        else:
            passes = []
            for m, _ in MODES:
                passed = sum(c["setup_violation_count"] == c["hold_violation_count"] == 0
                             for c in sta[m].values())
                passes.append(f"{passed}/{len(CORNERS)}")
                lines += [f"**{m.upper()} closure** — {passed}/{len(CORNERS)} corners pass setup and hold.", ""]
            if run == "9t-228x28" or run in TRIALS:
                spef = sta["spef"]
                overview.append([f"[{run}](#{run})", *passes,
                                 *(f"{spef[c]['worst_slack_ns']:+.5f}" for c in SLOW),
                                 f"{min(c['worst_hold_slack_ns'] for c in spef.values()):+.5f}"])
        rows = [[c] + [f"{sta[m][c][key]:+.5f} ({sta[m][c][count]})" for m, _ in MODES
                       for key, count in (("worst_slack_ns", "setup_violation_count"),
                                          ("worst_hold_slack_ns", "hold_violation_count"))] for c in CORNERS]
        lines += ["Each slack is followed by its violating endpoint count in parentheses.", ""]
        lines += table(["Corner", "LEF setup", "LEF hold", "SPEF setup", "SPEF hold"], rows)
        lines += ["", "### Minimum slack per stage across 15 corners", ""]
        rows = []
        for name in names:
            row = [name]
            for m, _ in MODES:
                for kind in ("setup", "hold"):
                    paths = [(stages[m][c][name][kind], c) for c in CORNERS]
                    present = [(p["slack"], c) for p, c in paths if p]
                    if present:
                        require(len(present) == len(CORNERS), f"inconsistent {name} path coverage")
                        slack, corner = min(present)
                        row.append(f"{slack:+.6f} ({corner})")
                    else:
                        row.append("no path")
            rows.append(row)
        lines += table(["Stage", "LEF setup", "LEF hold", "SPEF setup", "SPEF hold"], rows)
        if base == HERE:
            lines += ["", "### Extracted LUT and BEL register paths at 1.62 V", ""]
            rows = []
            for c in SLOW:
                for name in ("lut-level1", "lut-level2", "bel-ce", "bel-sr", "bel-feedback"):
                    path = stages["spef"][c][name]["setup"]
                    setup_time = 20 - path["slack"] - path["arrival"]
                    rows.append([c, name, stepa.cells_text(path["cells"]), f"{setup_time:.3f}",
                                 f"{path['slack']:+.6f}"])
            lines += table(["Corner", "Path group", "Clock-to-Q and combinational delays (ns)",
                            "Setup time (ns)", "Slack (ns)"], rows)
        lines += [""]
    intro = ["# ADR-0007 timing measurements for issues #380 and #388", "",
             "Every route is graded with a 20 ns ideal clock, zero input and output delays, and all "
             "15 pre-registered corners. All configuration ports are timed. Slacks are in ns.", "",
             "## 9-track repair sweep", "",
             "A corner passes when setup and hold each have nonnegative slack, zero TNS and zero violations.", ""]
    return "\n".join(intro + table(["Run", "LEF pass", "SPEF pass", "Hot 1.62 V SPEF setup",
                                    "Cold 1.62 V SPEF setup", "Minimum SPEF hold"], overview) + [""] + lines)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    summary = HERE / "summary.md"
    try:
        output = render()
    except ValueError as error:
        sys.exit(str(error))
    if args.check:
        if output != summary.read_text():
            sys.exit("summary.md differs from the routed evidence")
        print(f"Verified {len(BASELINES)} baselines and {len(TRIALS)} repair trials.")
    else:
        summary.write_text(output)
