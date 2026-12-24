#!/usr/bin/env python3
"""Derive the three summary records of `item5-24um-fullspef/` (issue #347).

    python3 -I measurements/item5-24um-fullspef/summarize.py

Called by `run.sh` after the extraction and the two `klt sta` runs, while the
per-request OpenROAD logs under `.klt/` still exist. Writes, next to itself:

  lost-nets.json      the 36 nets the committed SPEF lost, each with its
                      spelling in the DEF, the routed netlist, the committed
                      SPEF, the committed STA report's missing sample, the
                      re-extract's nets[] and the re-extracted SPEF, plus the
                      *D_NET total capacitance both extractions give it
  reader-warnings.json the read_spef warnings of every corner of both runs,
                      grouped by OpenSTA code and message shape, read from the
                      retained stdout.log of each corner's OpenROAD run; plus
                      the static count of *CAP rows in each SPEF that name a
                      promoted internal net (the structural cause of STA-1656)
  comparison.json     per corner: the committed LEF-only and partial-SPEF
                      numbers, the control re-run (committed SPEF bytes on
                      this engine) and the full-SPEF re-run, with the deltas

Everything is transcribed from the reports and logs; nothing is re-measured
and no conclusion is drawn here. Standard library only.
"""
import hashlib
import json
import re
import sys
from collections import Counter, OrderedDict
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
COMMITTED = ROOT / "measurements" / "item5-24um"
DEF = ROOT / "layout" / "logic_tile_routed.def"
NETLIST = ROOT / "layout" / "logic_tile_routed_routed.v"

COMMITTED_SPEF = COMMITTED / "logic_tile_routed.spef"
COMMITTED_SPEF_REPORT = COMMITTED / "sta-spef.report.json"
COMMITTED_LEF_REPORT = COMMITTED / "sta-lef-only.report.json"
CONTROL_REPORT = HERE / "sta-control-spef.report.json"
FULL_SPEF = HERE / "logic_tile_routed.spef"
FULL_EXTRACT = HERE / "extract.report.json"
FULL_REPORT = HERE / "sta-spef.report.json"

WARNING_RE = re.compile(r"^\[WARNING ([A-Z]+-\d+)\] (.*)$")
SPEF_LINE_RE = re.compile(r"^(\S+\.spef) line (\d+), (.*)$")
DNET_RE = re.compile(r"^\*D_NET\s+(\S+)\s+(\S+)")


def unescape(name):
    return name.replace("\\", "")


def sha256(path):
    return "sha256:" + hashlib.sha256(Path(path).read_bytes()).hexdigest()


def load(path):
    return json.loads(Path(path).read_text())


def corners_by_name(report):
    return OrderedDict((c["corner"], c) for c in report["corners"])


def read_def_nets(def_path):
    """{unescape(name): raw DEF name} over NETS and SPECIALNETS."""
    nets = {}
    section = None
    for raw in Path(def_path).read_text().splitlines():
        if raw.startswith(("NETS ", "SPECIALNETS ")):
            section = "nets"
            continue
        if raw.startswith(("END NETS", "END SPECIALNETS")):
            section = None
            continue
        m = re.match(r"^\s*-\s+(\S+)", raw)
        if section == "nets" and m:
            nets[unescape(m.group(1))] = m.group(1)
    return nets


def read_def_pins(def_path):
    pins = set()
    section = None
    for raw in Path(def_path).read_text().splitlines():
        if raw.startswith("PINS "):
            section = "pins"
            continue
        if raw.startswith("END PINS"):
            section = None
            continue
        m = re.match(r"^\s*-\s+(\S+)", raw)
        if section == "pins" and m:
            pins.add(unescape(m.group(1)))
    return pins


def read_spef(spef_path):
    """(dnet_raw: {name, total_cap, cap_rows, conns}, ports_raw: [raw])."""
    dnets = {}
    ports = []
    section = None
    current = None
    for raw in Path(spef_path).read_text().splitlines():
        if raw.startswith("*PORTS"):
            section = "ports"
            continue
        m = DNET_RE.match(raw)
        if m:
            current = m.group(1)
            dnets[unescape(current)] = {
                "spef_name": current,
                "total_cap_ff": float(m.group(2)),
                "cap_rows": [],
                "conns": [],
            }
            section = None
            continue
        if raw.startswith("*CONN"):
            section = "conn"
            continue
        if raw.startswith("*CAP"):
            section = "cap"
            continue
        if raw.startswith("*RES"):
            section = "res"
            continue
        if raw.startswith("*END"):
            current = None
            section = None
            continue
        if not raw.strip():
            continue
        if section == "conn" and current is not None and raw.startswith(("*I ", "*P ", "*D ")):
            dnets[unescape(current)]["conns"].append(raw.split())
            continue
        if raw.startswith("*"):
            continue
        if section == "ports":
            ports.append(raw.split()[0])
        elif section == "cap" and current is not None:
            dnets[unescape(current)]["cap_rows"].append(raw.split())
    return dnets, ports


def netlist_wire_token(name):
    """The escaped-identifier token the routed netlist declares for `name`."""
    for raw in NETLIST.read_text().splitlines():
        s = raw.strip()
        if s.startswith("wire \\" + name + " "):
            return s.split()[1]
    return None


def lost_nets(def_nets, committed_dnets, full_dnets, committed_report):
    missing = sorted(set(def_nets) - set(committed_dnets))
    sample = set()
    for c in committed_report["corners"]:
        sample |= set(c["spef_annotation"].get("design_nets_missing_sample") or [])
    full_extract = load(FULL_EXTRACT)
    extract_names = {unescape(n["name"]): n["name"] for n in full_extract["nets"]}
    rename_warning = next(
        (w for w in full_extract["warnings"] if "hierarchical names containing '.'" in w),
        None,
    )
    rows = []
    for n in missing:
        d = def_nets[n]
        renamed = n.replace(".", "_")
        rows.append(
            {
                "def": d,
                "netlist": netlist_wire_token(n),
                "committed_spef_dnet": (
                    committed_dnets[renamed]["spef_name"] if renamed in committed_dnets else None
                ),
                "committed_sta_missing_sample": n if n in sample else None,
                "full_extract_nets": extract_names.get(renamed),
                "full_spef_dnet": full_dnets[n]["spef_name"],
                "total_cap_ff_committed": (
                    committed_dnets[renamed]["total_cap_ff"] if renamed in committed_dnets else None
                ),
                "total_cap_ff_full": full_dnets[n]["total_cap_ff"],
                "cap_rows_committed": (
                    len(committed_dnets[renamed]["cap_rows"]) if renamed in committed_dnets else None
                ),
                "cap_rows_full": len(full_dnets[n]["cap_rows"]),
                "committed_conn": [
                    " ".join(t) for t in committed_dnets[renamed]["conns"]
                ]
                if renamed in committed_dnets
                else None,
                "full_conn": [" ".join(t) for t in full_dnets[n]["conns"]],
            }
        )
    common = sorted(set(committed_dnets) & set(full_dnets))
    return {
        "count": len(rows),
        "def_net_count": len(def_nets),
        "committed_spef_dnet_count": len(committed_dnets),
        "full_spef_dnet_count": len(full_dnets),
        "rename_step": "klt extract --spef: the SPICE-safe net name (`.` -> `_`, "
        "applied because `.` is ngspice's hierarchy separator) is written as the "
        "*D_NET name whenever the net is promoted to a top-level port, which is "
        "every labelled net without --def-pins; kept internal by --def-pins, the "
        "same net is written under its DEF name",
        "extract_rename_warning": rename_warning,
        "common_dnet_count": len(common),
        "same_total_cap_on_common_dnets": all(
            committed_dnets[k]["total_cap_ff"] == full_dnets[k]["total_cap_ff"]
            for k in common
        ),
        "nets": rows,
    }


def group_log(stdout_path, def_nets):
    """Counts by code and by message shape from one OpenROAD stdout.log, plus
    the distinct names each 'not found' code printed and what they are."""
    by_code = Counter()
    by_shape = Counter()
    pins, nets = set(), set()
    for raw in Path(stdout_path).read_text().splitlines():
        m = WARNING_RE.match(raw)
        if not m or not m.group(1).startswith("STA-"):
            continue
        code, msg = m.group(1), m.group(2)
        by_code[code] += 1
        lm = SPEF_LINE_RE.match(msg)
        if lm:
            body = lm.group(3)
            nm = re.match(r"^(pin|net) (.*) not found\.$", body)
            if nm:
                shape = f"{code} <file> line N, {nm.group(1)} <name> not found."
                (pins if nm.group(1) == "pin" else nets).add(nm.group(2))
            else:
                shape = f"{code} <file> line N, {body}"
        else:
            shape = f"{code} {msg}"
        by_shape[shape] += 1

    def classify(names):
        out = {"distinct": len(names), "def_internal_nets": 0, "not_def_nets": 0,
               "not_def_nets_sample": [], "def_internal_nets_sample": []}
        for n in sorted(names):
            if n.replace("\\", "") in def_nets:
                out["def_internal_nets"] += 1
                out["def_internal_nets_sample"].append(n)
            else:
                out["not_def_nets"] += 1
                out["not_def_nets_sample"].append(n)
        out["def_internal_nets_sample"] = out["def_internal_nets_sample"][:12]
        out["not_def_nets_sample"] = out["not_def_nets_sample"][:40]
        return out

    return {
        "by_code": dict(sorted(by_code.items())),
        "by_shape": dict(sorted(by_shape.items())),
        "sta_1656_pins": classify(pins),
        "sta_1650_nets": classify(nets),
    }


def reader_warnings(control_report, full_report, def_nets, def_pins, committed_ports, full_ports):
    def per_corner(report):
        out = OrderedDict()
        for c in report["corners"]:
            log = c.get("engine_log") or {}
            inv = log.get("invocation_id")
            stdout = (log.get("stdout_path") or {}).get("path")
            if stdout:
                path = Path(stdout) if Path(stdout).is_absolute() else ROOT / stdout
            else:
                path = HERE / ".klt" / "sta" / "openroad-logs" / str(inv) / "stdout.log"
            if not path.is_file():
                out[c["corner"]] = {"log": str(path), "error": "stdout.log not retained"}
                continue
            g = group_log(path, def_nets)
            sa = c["spef_annotation"]
            out[c["corner"]] = {
                "log": str(path.relative_to(ROOT)) if path.is_relative_to(ROOT) else str(path),
                "by_code": g["by_code"],
                "by_shape": g["by_shape"],
                "sta_1656_pins": g["sta_1656_pins"],
                "sta_1650_nets": g["sta_1650_nets"],
                "log_sta_total": sum(g["by_code"].values()),
                "report_reader_warning_count": sa["reader_warning_count"],
                "report_nets_annotated": sa["nets_annotated"],
                "report_nets_total": sa["nets_total"],
                "report_unannotated_driver_count": sa["unannotated_driver_count"],
                "report_partially_unannotated_driver_count": sa[
                    "partially_unannotated_driver_count"
                ],
            }
        return out

    def cap_rows_naming_promoted(dnets, ports_raw, pins):
        """*CAP rows whose node names a *PORTS entry that is not a DEF pin."""
        promoted = {unescape(p) for p in ports_raw} - pins
        rows = 0
        names = set()
        for d in dnets.values():
            for row in d["cap_rows"]:
                nodes = row[1:3] if len(row) == 4 else row[1:2]
                hit = [unescape(n) for n in nodes if unescape(n) in promoted]
                if hit:
                    rows += 1
                    names |= set(hit)
        return {
            "cap_rows_naming_a_promoted_internal_net": rows,
            "distinct_promoted_nets_so_named": len(names),
            "ports_entries": len(ports_raw),
            "def_pins": len(pins),
            "promoted_internal_nets": len(promoted),
        }

    return {
        "control": {
            "spef": str(COMMITTED_SPEF.relative_to(ROOT)),
            "spef_sha256": sha256(COMMITTED_SPEF),
            "report": str(CONTROL_REPORT.relative_to(ROOT)),
            "static": cap_rows_naming_promoted(
                read_spef(COMMITTED_SPEF)[0], committed_ports, def_pins
            ),
            "per_corner": per_corner(control_report),
        },
        "full": {
            "spef": str(FULL_SPEF.relative_to(ROOT)),
            "spef_sha256": sha256(FULL_SPEF),
            "report": str(FULL_REPORT.relative_to(ROOT)),
            "static": cap_rows_naming_promoted(read_spef(FULL_SPEF)[0], full_ports, def_pins),
            "per_corner": per_corner(full_report),
        },
        "committed_report_reader_warning_count": {
            c["corner"]: c["spef_annotation"]["reader_warning_count"]
            for c in load(COMMITTED_SPEF_REPORT)["corners"]
        },
    }


def path_fields(c):
    p = c.get("worst_setup_path") or {}
    return {
        "startpoint": p.get("startpoint"),
        "endpoint": p.get("endpoint"),
        "slack_ns": p.get("slack_ns"),
        "check_type": p.get("check_type"),
    }


def corner_fields(c):
    return {
        "worst_slack_ns": c["worst_slack_ns"],
        "total_negative_slack_ns": c["total_negative_slack_ns"],
        "setup_violation_count": c["setup_violation_count"],
        "worst_hold_slack_ns": c["worst_hold_slack_ns"],
        "total_negative_hold_slack_ns": c["total_negative_hold_slack_ns"],
        "hold_violation_count": c["hold_violation_count"],
        "timing_status": c["timing_status"],
        "worst_setup_path": path_fields(c),
    }


def comparison(committed_lef, committed_spef, control, full):
    lef = corners_by_name(committed_lef)
    com = corners_by_name(committed_spef)
    ctl = corners_by_name(control)
    ful = corners_by_name(full)
    assert list(com) == list(ctl) == list(ful), "corner sets differ"
    rows = []
    for corner in ful:
        c, k, t = com[corner], ctl[corner], ful[corner]
        control_identical = (
            c["worst_slack_ns"] == k["worst_slack_ns"]
            and c["total_negative_slack_ns"] == k["total_negative_slack_ns"]
            and c["worst_hold_slack_ns"] == k["worst_hold_slack_ns"]
        )
        rows.append(
            {
                "corner": corner,
                "lef_only_committed": {
                    "worst_slack_ns": lef[corner]["worst_slack_ns"]
                    if corner in lef
                    else None,
                    "total_negative_slack_ns": lef[corner]["total_negative_slack_ns"]
                    if corner in lef
                    else None,
                },
                "spef_partial_committed": corner_fields(c),
                "spef_partial_control_rerun": corner_fields(k),
                "control_identical_to_committed": control_identical,
                "spef_full": corner_fields(t),
                "delta_worst_slack_ns_full_minus_committed": round(
                    t["worst_slack_ns"] - c["worst_slack_ns"], 5
                ),
                "delta_tns_ns_full_minus_committed": round(
                    t["total_negative_slack_ns"] - c["total_negative_slack_ns"], 3
                ),
                "setup_pass_committed": c["worst_slack_ns"] >= 0,
                "setup_pass_full": t["worst_slack_ns"] >= 0,
            }
        )
    passing_committed = [r["corner"] for r in rows if r["setup_pass_committed"]]
    passing_full = [r["corner"] for r in rows if r["setup_pass_full"]]
    deltas = [r["delta_worst_slack_ns_full_minus_committed"] for r in rows]
    worst_committed = min(rows, key=lambda r: r["spef_partial_committed"]["worst_slack_ns"])
    worst_full = min(rows, key=lambda r: r["spef_full"]["worst_slack_ns"])
    return {
        "committed_spef_report": str(COMMITTED_SPEF_REPORT.relative_to(ROOT)),
        "committed_spef_report_sha256": sha256(COMMITTED_SPEF_REPORT),
        "committed_lef_report": str(COMMITTED_LEF_REPORT.relative_to(ROOT)),
        "committed_lef_report_sha256": sha256(COMMITTED_LEF_REPORT),
        "control_report": str(CONTROL_REPORT.relative_to(ROOT)),
        "control_report_sha256": sha256(CONTROL_REPORT),
        "full_report": str(FULL_REPORT.relative_to(ROOT)),
        "full_report_sha256": sha256(FULL_REPORT),
        "engines": {
            "committed_spef": committed_spef["engine_version"],
            "control": control["engine_version"],
            "full": full["engine_version"],
        },
        "klt": {
            "committed_spef": committed_spef["provenance"]["klt_version"],
            "control": control["provenance"]["klt_version"],
            "full": full["provenance"]["klt_version"],
        },
        "constraints_identical": (
            committed_spef.get("clock_mode") == control.get("clock_mode") == full.get("clock_mode")
        ),
        "control_identical_to_committed_all_corners": all(
            r["control_identical_to_committed"] for r in rows
        ),
        "corners": len(rows),
        "setup_passing_committed": passing_committed,
        "setup_passing_full": passing_full,
        "setup_flipped_pass_to_fail": sorted(set(passing_committed) - set(passing_full)),
        "setup_flipped_fail_to_pass": sorted(set(passing_full) - set(passing_committed)),
        "delta_worst_slack_ns": {
            "min": min(deltas),
            "min_corner": min(rows, key=lambda r: r["delta_worst_slack_ns_full_minus_committed"])[
                "corner"
            ],
            "max": max(deltas),
            "max_corner": max(rows, key=lambda r: r["delta_worst_slack_ns_full_minus_committed"])[
                "corner"
            ],
        },
        "min_hold_slack_ns": {
            "committed": min(r["spef_partial_committed"]["worst_hold_slack_ns"] for r in rows),
            "full": min(r["spef_full"]["worst_hold_slack_ns"] for r in rows),
        },
        "worst_setup_corner": {
            "committed": worst_committed["corner"],
            "full": worst_full["corner"],
        },
        "per_corner": rows,
    }


def main():
    def_nets = read_def_nets(DEF)
    def_pins = read_def_pins(DEF)
    committed_dnets, committed_ports = read_spef(COMMITTED_SPEF)
    full_dnets, full_ports = read_spef(FULL_SPEF)
    committed_spef_report = load(COMMITTED_SPEF_REPORT)
    committed_lef = load(COMMITTED_LEF_REPORT)
    control = load(CONTROL_REPORT)
    full = load(FULL_REPORT)

    out = {
        "lost-nets.json": lost_nets(
            def_nets, committed_dnets, full_dnets, committed_spef_report
        ),
        "reader-warnings.json": reader_warnings(
            control, full, def_nets, def_pins, committed_ports, full_ports
        ),
        "comparison.json": comparison(committed_lef, committed_spef_report, control, full),
    }
    for name, doc in out.items():
        (HERE / name).write_text(json.dumps(doc, indent=2) + "\n")
        print(f"wrote measurements/item5-24um-fullspef/{name}")
    ln = out["lost-nets.json"]
    print(
        f"lost nets: {ln['count']} (DEF {ln['def_net_count']}, committed SPEF "
        f"{ln['committed_spef_dnet_count']}, full SPEF {ln['full_spef_dnet_count']}); "
        f"*D_NET totals identical on the {ln['common_dnet_count']} common nets: "
        f"{ln['same_total_cap_on_common_dnets']}"
    )
    cmp_ = out["comparison.json"]
    print(
        f"control == committed at all corners: {cmp_['control_identical_to_committed_all_corners']}; "
        f"setup passing committed {len(cmp_['setup_passing_committed'])} -> full "
        f"{len(cmp_['setup_passing_full'])}; flipped to fail: "
        f"{cmp_['setup_flipped_pass_to_fail']}; delta WNS "
        f"[{cmp_['delta_worst_slack_ns']['min']}, {cmp_['delta_worst_slack_ns']['max']}] ns"
    )
    rw = out["reader-warnings.json"]
    for run in ("control", "full"):
        codes = Counter()
        for c in rw[run]["per_corner"].values():
            codes[tuple(sorted(c.get("by_code", {}).items()))] += 1
        print(f"{run} reader warnings by code per corner: {dict(codes)}; static: {rw[run]['static']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
