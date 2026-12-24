#!/usr/bin/env python3
"""Fail when any net of a routed design lacks parasitics (issue #347).

    python3 -I measurements/check_spef_annotation.py --def DEF --spef SPEF
    python3 -I measurements/check_spef_annotation.py --def DEF --spef SPEF \\
        --report STA_REPORT.json [--report STA_REPORT.json ...]
    python3 -I measurements/check_spef_annotation.py ... --json OUT.json

Static half (--def, --spef): every net the DEF's NETS and SPECIALNETS
sections name must carry a `*D_NET` block in the SPEF with at least one
`*CAP` row, and the SPEF's `*PORTS` must be exactly the DEF's PINS. A net
whose block is absent -- or present but emptied -- is reported by its DEF
name. Names are compared with every backslash removed, so the two spellings
klt 0.9.2 writes for one net (`g_slice\\[0\\]_u_slice\\/_00_` without
`--def-pins`, `g_slice\\[0\\]\\.u_slice/_00_` with it) both match the DEF's
`g_slice\\[0\\].u_slice/_00_`.

Report half (--report, repeatable): a `klt sta` report that read the SPEF
must show, at every corner, `nets_annotated == nets_total ==
design_nets_total`, no unannotated, partially unannotated or floating driver,
no `read_spef` reader warning, and `annotation_complete: true`. Its
`provenance.input.content_hash` must be the sha256 of the DEF passed in, and
its `nets_total` must equal the DEF's net count, so a report cannot vouch
for a design it did not link. The report's own samples name what it lost;
the static half names the rest.

Why both halves: the committed `item5-24um` record shows a report that
counts 333 of 369 nets but samples only 20 of the 36 it lost, and a SPEF
whose 369 `*PORTS` entries (176 of them internal nets promoted by an extract
run without `--def-pins`) produced 1,001 STA-1656 "pin ... not found" reader
warnings and 140 partially unannotated drivers on top of the 36 lost nets.

A partially unannotated driver fails this check: its net is annotated but
some of its pins are not, so the slack at that pin excludes parasitics the
extraction did produce. Reader warnings fail it too: each one is a SPEF
record the reader discarded.

Standard library only; no PDK, no klt, no OpenROAD. Exit 0 when every check
passes, 1 otherwise, 2 on a usage or parse error. Nothing is written unless
--json is given.
"""
import argparse
import hashlib
import json
import re
import sys
from pathlib import Path

DNET_RE = re.compile(r"^\*D_NET\s+(\S+)\s+(\S+)")
DEF_NET_RE = re.compile(r"^\s*-\s+(\S+)")


def unescape(name):
    """Drop every backslash: DEF, SPEF and Verilog spellings of one name."""
    return name.replace("\\", "")


def read_def(def_path):
    """Return (nets, pins): the DEF's NETS+SPECIALNETS names and PINS names."""
    nets = []
    pins = []
    section = None
    for raw in Path(def_path).read_text().splitlines():
        if raw.startswith(("NETS ", "SPECIALNETS ")):
            section = "nets"
            continue
        if raw.startswith("PINS "):
            section = "pins"
            continue
        if raw.startswith(("END NETS", "END SPECIALNETS")):
            section = None
            continue
        if raw.startswith("END PINS"):
            section = None
            continue
        m = DEF_NET_RE.match(raw)
        if m is None:
            continue
        if section == "nets":
            nets.append(unescape(m.group(1)))
        elif section == "pins":
            pins.append(unescape(m.group(1)))
    if not nets:
        raise ValueError(f"{def_path}: no NETS/SPECIALNETS entries parsed")
    if not pins:
        raise ValueError(f"{def_path}: no PINS entries parsed")
    return nets, pins


def read_spef(spef_path):
    """Return (dnet_cap_rows, ports): CAP row count per *D_NET, and *PORTS names.

    A *D_NET with no *CAP section, or an empty one, maps to 0.
    """
    cap_rows = {}
    ports = []
    section = None
    current = None
    for raw in Path(spef_path).read_text().splitlines():
        if raw.startswith("*PORTS"):
            section = "ports"
            continue
        m = DNET_RE.match(raw)
        if m:
            current = unescape(m.group(1))
            cap_rows.setdefault(current, 0)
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
        if not raw.strip() or raw.startswith("*"):
            continue
        if section == "ports":
            ports.append(unescape(raw.split()[0]))
        elif section == "cap" and current is not None:
            cap_rows[current] += 1
    if not cap_rows:
        raise ValueError(f"{spef_path}: no *D_NET blocks parsed")
    return cap_rows, ports


def sha256_file(path):
    return "sha256:" + hashlib.sha256(Path(path).read_bytes()).hexdigest()


def sample(names, limit=20):
    names = sorted(names)
    shown = names[:limit]
    more = len(names) - len(shown)
    return ", ".join(shown) + (f", +{more} more" if more > 0 else "")


def check_static(def_path, spef_path):
    """Every DEF net has a *D_NET with CAP rows; *PORTS equals PINS."""
    failures = []
    nets, pins = read_def(def_path)
    cap_rows, ports = read_spef(spef_path)

    missing = sorted(set(nets) - set(cap_rows))
    if missing:
        failures.append(
            f"{len(missing)} of {len(set(nets))} DEF nets have no *D_NET block in "
            f"{spef_path}: {sample(missing)}"
        )
    emptied = sorted(n for n in nets if cap_rows.get(n) == 0)
    if emptied:
        failures.append(
            f"{len(emptied)} DEF net(s) have a *D_NET block with no *CAP row in "
            f"{spef_path}: {sample(emptied)}"
        )

    # Name an extra port by the DEF net it is: klt writes the 36 dotted
    # slice nets under their SPICE-safe spelling (`.` -> `_`) once promoted.
    def_spelling = {n.replace(".", "_"): n for n in nets}
    extra_ports = sorted(set(ports) - set(pins))
    if extra_ports:
        labeled = sorted(def_spelling.get(p, p) for p in extra_ports)
        failures.append(
            f"{len(extra_ports)} of {len(set(ports))} *PORTS entries in {spef_path} "
            f"are not DEF pins but internal nets (every labelled net was written "
            f"as a top-level port -- the signature of an extract run without "
            f"--def-pins), DEF spellings: {sample(labeled)}"
        )
    missing_ports = sorted(set(pins) - set(ports))
    if missing_ports:
        failures.append(
            f"{len(missing_ports)} DEF pins are missing from *PORTS in {spef_path}: "
            f"{sample(missing_ports)}"
        )

    stats = {
        "def_nets": len(set(nets)),
        "def_pins": len(set(pins)),
        "spef_dnet": len(cap_rows),
        "spef_ports": len(set(ports)),
        "nets_missing_dnet": missing,
        "nets_without_cap": emptied,
        "ports_not_def_pins": extra_ports,
        "def_pins_not_ports": missing_ports,
    }
    return failures, stats


def check_report(report_path, def_sha, def_net_count):
    """Every corner fully annotated, and the report bound to this DEF.

    Returns (report_failures, corner_failures, corners): report-level
    messages; one {corner, message} per failing corner check; the
    spef_annotation block of every corner.
    """
    report_failures = []
    corner_failures = []
    rep = json.loads(Path(report_path).read_text())
    if rep.get("status") != "ok":
        report_failures.append(f"{report_path}: status {rep.get('status')!r}, not 'ok'")
    got = (rep.get("provenance") or {}).get("input", {}).get("content_hash")
    if got != def_sha:
        report_failures.append(
            f"{report_path}: provenance.input.content_hash {got} is not the DEF's "
            f"{def_sha}"
        )
    corners = rep.get("corners") or []
    if not corners:
        report_failures.append(f"{report_path}: no corners")
    seen = []
    for c in corners:
        corner = c.get("corner")
        sa = c.get("spef_annotation")
        if not isinstance(sa, dict):
            corner_failures.append({"corner": corner, "message": "no spef_annotation block"})
            seen.append({"corner": corner, "spef_annotation": None})
            continue
        seen.append({"corner": corner, "spef_annotation": sa})
        msgs = []
        if sa.get("nets_total") != def_net_count:
            msgs.append(
                f"nets_total {sa.get('nets_total')} is not the DEF's "
                f"{def_net_count} net(s)"
            )
        lost = sa.get("design_nets_missing_sample") or []
        if (
            sa.get("nets_annotated") != sa.get("nets_total")
            or sa.get("design_nets_annotated") != sa.get("design_nets_total")
            or lost
            or sa.get("annotation_complete") is not True
        ):
            msgs.append(
                f"{sa.get('nets_annotated')} of {sa.get('nets_total')} nets annotated "
                f"(design nets {sa.get('design_nets_annotated')} of "
                f"{sa.get('design_nets_total')}); missing nets named by the report: "
                f"{sample(lost) if lost else '(none sampled)'}"
            )
        for key, label in (
            ("unannotated_driver_count", "unannotated driver(s)"),
            ("partially_unannotated_driver_count", "partially unannotated driver(s)"),
            ("floating_driver_count", "floating driver(s)"),
        ):
            if sa.get(key):
                msgs.append(
                    f"{sa[key]} {label}: "
                    f"{sample(sa.get(key.replace('_count', '_sample')) or [])}"
                )
        if sa.get("reader_warning_count"):
            msgs.append(
                f"{sa['reader_warning_count']} read_spef reader warning(s), each a "
                f"SPEF record discarded"
            )
        corner_failures += [{"corner": corner, "message": m} for m in msgs]
    return report_failures, corner_failures, seen


def print_corner_failures(report_path, corner_failures, n_corners):
    """One line per distinct message; the corners sharing it are collapsed."""
    by_msg = {}
    for f in corner_failures:
        by_msg.setdefault(f["message"], []).append(f["corner"])
    for msg, corners in by_msg.items():
        if len(corners) == n_corners:
            where = f"all {n_corners} corners"
        else:
            where = sample(corners, limit=6)
        print(f"check-spef-annotation: FAIL: {report_path} [{where}]: {msg}", file=sys.stderr)


def main(argv=None):
    ap = argparse.ArgumentParser(
        description="Fail when any net lacks parasitics in a SPEF or in the "
        "klt sta report that read it."
    )
    ap.add_argument(
        "--def", dest="def_file", required=True, help="routed DEF (NETS, SPECIALNETS, PINS)"
    )
    ap.add_argument("--spef", required=True, help="the SPEF read by klt sta")
    ap.add_argument(
        "--report",
        action="append",
        default=[],
        help="klt sta report that read --spef (repeatable)",
    )
    ap.add_argument("--json", help="also write the verdicts to this file")
    args = ap.parse_args(argv)

    try:
        def_sha = sha256_file(args.def_file)
        static_failures, stats = check_static(args.def_file, args.spef)
        reports = []
        n_report_failures = 0
        for rp in args.report:
            rf, cf, corners = check_report(rp, def_sha, stats["def_nets"])
            n_report_failures += len(rf) + len(cf)
            reports.append(
                {"report": str(rp), "failures": rf + cf, "corners": corners}
            )
            for m in rf:
                print(f"check-spef-annotation: FAIL: {m}", file=sys.stderr)
            print_corner_failures(rp, cf, len(corners))
    except (OSError, ValueError, json.JSONDecodeError) as e:
        print(f"check-spef-annotation: error: {e}", file=sys.stderr)
        return 2

    for m in static_failures:
        print(f"check-spef-annotation: FAIL: {m}", file=sys.stderr)
    passed = not static_failures and n_report_failures == 0
    if args.json:
        Path(args.json).write_text(
            json.dumps(
                {
                    "def": str(args.def_file),
                    "def_sha256": def_sha,
                    "spef": str(args.spef),
                    "spef_sha256": sha256_file(args.spef),
                    "passed": passed,
                    "static": stats,
                    "static_failures": static_failures,
                    "reports": reports,
                },
                indent=2,
            )
            + "\n"
        )

    if not passed:
        print(
            f"check-spef-annotation: {len(static_failures)} static and "
            f"{n_report_failures} report failure(s) over {stats['def_nets']} DEF nets",
            file=sys.stderr,
        )
        return 1
    print(
        f"check-spef-annotation: ok: all {stats['def_nets']} DEF nets carry parasitics in "
        f"{args.spef} ({stats['spef_dnet']} *D_NET, {stats['spef_ports']} *PORTS = DEF PINS)"
        + (f"; {len(reports)} report(s) fully annotated at every corner" if reports else "")
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
