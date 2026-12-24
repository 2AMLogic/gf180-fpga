#!/usr/bin/env bash
# T1 item 5 on the committed 24 um-pitch routed stream, with the SPEF
# re-extracted so that every net keeps its DEF name (issue #347). The
# committed `item5-24um/` record annotated 333 of 369 nets: its extract ran
# `--def-net-names --def-net-connections` without `--def-pins`, so klt wrote
# every labelled net as a top-level port and gave the 36 nets whose DEF name
# contains a '.' their SPICE-safe name (`.` -> `_`) in the SPEF. OpenSTA then
# found neither those 36 nets (STA-1650) nor the bare-name port hubs the other
# *CAP rows point at (STA-1656). klt's own extract report said so in
# `warnings`. Produces, in this directory, and replaces nothing under
# `item5-24um/` (that record is cited by `manifests/gf180-fpga.json` and its
# SPEF is byte-pinned by `measurements/item7/inputs.sha256`):
#
#   extract.report.json + logic_tile_routed.spef   klt extract --parasitics
#                                                   --spef --def-net-names
#                                                   --def-net-connections
#                                                   --def-pins
#   sta-control-spef.{request,report}.json   klt sta, 15 corners, reading the
#                                            COMMITTED item5-24um SPEF on this
#                                            engine -- proves the engine
#                                            reproduces the committed numbers
#                                            bit for bit, so the deltas below
#                                            are the SPEF's alone
#   sta-spef.{request,report}.json           klt sta, 15 corners, reading the
#                                            re-extracted SPEF
#   sta-noncfg-spef.{request,report}.json    diagnostic: the graded failing
#                                            corners with .false_path_from over
#                                            every cfg[*] input (as run-fleet.sh)
#   annotation-check.json                    measurements/check_spef_annotation.py
#                                            on both pairs: the committed pair
#                                            must FAIL, the re-extracted pair
#                                            must PASS, naming every net
#   lost-nets.json, reader-warnings.json, comparison.json   summarize.py
#
# The pre-registered constraints (comment on #27, 2026-11-05) are the
# committed `item5-24um/sta-spef.request.json`'s, unchanged: 20 ns on clk, I/O
# delays 0, ideal clock, all 15 gf180mcu_fd_sc_mcu7t5v0 corners. The graded
# runs carry no exclusion. Nothing here tunes or relaxes them.
#
# Runs as-is on a dispatch worker with the PDK in ciel's store and OpenROAD on
# PATH (about two minutes: one extract, three klt sta requests), or as a
# repo-script job on the batch fleet's heavy image (repo-script-submit.py
# --wait-for-capacity 600 with requirements-fleet.txt beside this file). The
# klt pin (flow/pdk.json: klayout-tools==0.9.2, klayout==0.30.12) is forced
# via flow/klt.sh (uvx) or a throwaway venv; the host klt is never used.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$here/../.."
rel="$(realpath --relative-to="$PWD" "$here")"
committed="measurements/item5-24um"

for tool in jq python3 openroad; do
  command -v "$tool" >/dev/null 2>&1 || { echo "::error::$tool is required" >&2; exit 2; }
done

# --- pinned klt, independent of whatever klt the host/image carries ----------
if command -v uvx >/dev/null 2>&1; then
  # shellcheck disable=SC1091
  source flow/klt.sh
else
  venv="$(mktemp -d)/klt-pin"
  python3 -m venv "$venv"
  "$venv/bin/pip" install --quiet "$(jq -er .klt_spec flow/pdk.json)" "$(jq -er .klayout_spec flow/pdk.json)"
  klt() { "$venv/bin/klt" "$@"; }
fi
klt --version
openroad -version || true

# --- PDK: the image's bake-time root if it carries the pin, else a ciel -----
# bootstrap into a run-local store (the item5-24um/run-fleet.sh pattern: the
# deployed heavy AMI resolves no PDK_ROOT, and pdk_revision_ok in
# flow/pdk-root.sh demands all four gf180mcu variants while an image ships a
# subset -- so this checks exactly what this run consumes: gf180mcuD at the
# pinned open_pdks revision with the mcu7t5v0 library).
rev="$(jq -er .open_pdks_revision flow/pdk.json)"
mapfile -t libs < <(jq -er '.libraries[]' flow/pdk.json)
ciel_ver="$(jq -er .installer.version flow/pdk.json)"

pdk_ok() {
  local root="$1" src got l
  src="$root/gf180mcuD/SOURCES"
  [[ -f "$src" ]] || return 1
  got="$(head -n1 "$src" | awk '{print $2}')"
  [[ "$got" == "$rev" ]] || return 1
  for l in "${libs[@]}"; do
    [[ -d "$root/gf180mcuD/libs.ref/$l" ]] || return 1
  done
  return 0
}

PDK_ROOT="${PDK_ROOT:-/opt/pdk}"
if pdk_ok "$PDK_ROOT"; then
  echo "PDK: $PDK_ROOT/gf180mcuD at open_pdks $rev (image-baked)"
elif pdk_ok "${CIEL_PDK_ROOT:-$HOME/.ciel}"; then
  # a dispatch worker's own ciel store (flow/pdk-root.sh step 3), when it
  # already carries the pin: adopt it rather than fetch the same revision
  PDK_ROOT="$(cd -P "${CIEL_PDK_ROOT:-$HOME/.ciel}" && pwd -P)"
  echo "PDK: $PDK_ROOT/gf180mcuD at open_pdks $rev (ciel store adopted)"
else
  command -v ciel >/dev/null 2>&1 || command -v uvx >/dev/null 2>&1 || {
    echo "::error::neither a pinned PDK at $PDK_ROOT nor ciel/uvx to bootstrap one" >&2
    exit 2
  }
  store="$(mktemp -d)/ciel-store"
  if command -v ciel >/dev/null 2>&1; then
    :
  else
    uvx --quiet --from "ciel==$ciel_ver" ciel --version >/dev/null
    ciel() { uvx --quiet --from "ciel==$ciel_ver" ciel "$@"; }
  fi
  inc=()
  for l in "${libs[@]}"; do inc+=(-l "$l"); done
  echo "bootstrapping the pinned PDK into $store (ciel $ciel_ver, open_pdks $rev)"
  ciel enable --pdk-root "$store" --pdk-family gf180mcu "${inc[@]}" "$rev"
  PDK_ROOT="$store"
  pdk_ok "$PDK_ROOT" || { echo "::error::bootstrapped PDK at $PDK_ROOT fails the pin check" >&2; exit 2; }
  echo "PDK: $PDK_ROOT/gf180mcuD at open_pdks $rev (ciel bootstrapped)"
fi

gds_sha="$(sha256sum layout/logic_tile_routed.gds | cut -d' ' -f1)"
def_sha="$(sha256sum layout/logic_tile_routed.def | cut -d' ' -f1)"
committed_spef_sha="$(sha256sum "$committed/logic_tile_routed.spef" | cut -d' ' -f1)"
echo "GDS sha256:$gds_sha"
echo "DEF sha256:$def_sha"
echo "committed SPEF sha256:$committed_spef_sha"

# --- 1. extract: committed GDS -> SPEF, this time with --def-pins -----------
scratch="$(mktemp -d)"
klt extract layout/logic_tile_routed.gds \
  --deck gf180mcu \
  --pdk gf180mcuD --pdk-root "$PDK_ROOT" \
  --parasitics --spef "$rel/logic_tile_routed.spef" \
  --def-net-names --def-net-connections layout/logic_tile_routed.def \
  --def-pins layout/logic_tile_routed.def \
  -o "$scratch/logic_tile_routed.sp" \
  --format json > "$rel/extract.report.json"
rm -rf "$scratch"
echo "extract: $(jq -r .status "$rel/extract.report.json"), $(jq -r '.parasitics.nets | length' "$rel/extract.report.json") parasitic nets, def_pin_promotion $(jq -c '.def_pin_promotion | {declared, promoted}' "$rel/extract.report.json")"

# --- the requests: the committed one's constraints, verbatim -----------------
jq --arg spef "../item5-24um/logic_tile_routed.spef" '.spef = $spef' \
  "$committed/sta-spef.request.json" > "$rel/sta-control-spef.request.json"
jq '.spef = "logic_tile_routed.spef"' \
  "$committed/sta-spef.request.json" > "$rel/sta-spef.request.json"
for run in control-spef spef; do
  echo "--- 2. klt sta $run ---"
  klt sta "$rel/sta-$run.request.json" \
    --pdk gf180mcuD --pdk-root "$PDK_ROOT" \
    --format json > "$rel/sta-$run.report.json"
  echo "sta $run: $(jq -r .status "$rel/sta-$run.report.json"), $(jq -r '[.corners[] | select(.setup_violation_count > 0)] | length' "$rel/sta-$run.report.json") setup-failing corners, $(jq -r '[.corners[].spef_annotation.nets_annotated] | unique | join(",")' "$rel/sta-$run.report.json") nets annotated"
done

# --- 3. diagnostic: the graded failing corners, cfg[*] false-pathed ---------
python3 - "$rel" <<'PY'
import json, sys
from pathlib import Path

root = Path(sys.argv[1])
cfg = []
in_pins = False
for line in Path("layout/logic_tile_routed.def").read_text().splitlines():
    if line.startswith("PINS"):
        in_pins = True
        continue
    if in_pins and line.startswith("END PINS"):
        break
    if in_pins and line.lstrip().startswith("- ") and "DIRECTION INPUT" in line:
        name = line.split()[1]
        if name.startswith("cfg["):
            cfg.append(name)
cfg.sort(key=lambda s: int(s[4:-1]))
assert cfg, "no cfg input ports found in the DEF"

graded = json.loads((root / "sta-spef.report.json").read_text())
failing = [
    c["corner"] for c in graded["corners"]
    if c.get("setup_violation_count", 0) > 0
    or (c.get("worst_slack_ns") is not None and c["worst_slack_ns"] < 0)
]
req_path = root / "sta-noncfg-spef.request.json"
if not failing:
    req_path.unlink(missing_ok=True)
    (root / "sta-noncfg-spef.report.json").unlink(missing_ok=True)
    print("noncfg spef: no failing corner, no diagnostic run")
else:
    req = json.loads((root / "sta-spef.request.json").read_text())
    req["pdk"]["corners"] = failing
    req["constraints"]["false_path_from"] = cfg
    req_path.write_text(json.dumps(req, indent=2) + "\n")
    print(f"noncfg spef: {len(cfg)} cfg ports false-pathed, corners {failing}")
PY
if [[ -f "$rel/sta-noncfg-spef.request.json" ]]; then
  klt sta "$rel/sta-noncfg-spef.request.json" \
    --pdk gf180mcuD --pdk-root "$PDK_ROOT" \
    --format json > "$rel/sta-noncfg-spef.report.json"
  echo "sta noncfg spef: done"
fi

# --- 4. the three summaries (needs the retained OpenROAD logs) ---------------
python3 -I "$rel/summarize.py"

# --- 5. the annotation check: committed pair fails, this pair passes --------
check() { python3 -I measurements/check_spef_annotation.py --def layout/logic_tile_routed.def "$@"; }
if check --spef "$committed/logic_tile_routed.spef" \
     --report "$committed/sta-spef.report.json" --json "$rel/.control-check.json"; then
  echo "::error::the committed partial record passed the annotation check" >&2
  exit 1
fi
full_reports=()
for r in "$rel/sta-spef.report.json" "$rel/sta-noncfg-spef.report.json"; do
  if [[ -f "$r" ]]; then full_reports+=(--report "$r"); fi
done
check --spef "$rel/logic_tile_routed.spef" "${full_reports[@]}" --json "$rel/.full-check.json"
jq -n --slurpfile control "$rel/.control-check.json" --slurpfile full "$rel/.full-check.json" \
  '{committed_pair: $control[0], reextracted_pair: $full[0]}' > "$rel/annotation-check.json"
rm -f "$rel/.control-check.json" "$rel/.full-check.json"
echo "annotation check: committed pair passed=$(jq -r '.committed_pair.passed' "$rel/annotation-check.json") ($(jq -r '.committed_pair.static.nets_missing_dnet | length' "$rel/annotation-check.json") nets without *D_NET, $(jq -r '[.committed_pair.reports[0].failures[] | select(type == "object")] | length' "$rel/annotation-check.json") corner failures); re-extracted pair passed=$(jq -r '.reextracted_pair.passed' "$rel/annotation-check.json")"

# --- 6. assertions: bindings, corner census, control identity ---------------
python3 - "$rel" "$gds_sha" "$def_sha" "$committed_spef_sha" <<'PY'
import hashlib, json, sys
from pathlib import Path

root = Path(sys.argv[1])
gds, deff, cspef = sys.argv[2:5]

def sha(p):
    return hashlib.sha256(Path(p).read_bytes()).hexdigest()

assert sha("layout/logic_tile_routed.gds") == gds
assert sha("layout/logic_tile_routed.def") == deff
assert sha("measurements/item5-24um/logic_tile_routed.spef") == cspef, "committed SPEF moved"

ex = json.loads((root / "extract.report.json").read_text())
assert ex["status"] == "extracted", ex["status"]
assert ex["provenance"]["input"]["content_hash"] == "sha256:" + gds, \
    "extract report is not bound to the committed GDS"
assert ex["provenance"]["klt_version"] == "0.9.2", ex["provenance"]["klt_version"]
assert ex["def_pin_promotion"]["declared"] == 193, ex["def_pin_promotion"]
assert ex["def_pin_promotion"]["promoted"] == 193, ex["def_pin_promotion"]

for name in ("sta-control-spef.report.json", "sta-spef.report.json"):
    rep = json.loads((root / name).read_text())
    assert rep["status"] == "ok", (name, rep["status"])
    assert rep["provenance"]["input"]["content_hash"] == "sha256:" + deff, \
        f"{name} is not bound to the committed DEF"
    assert len(rep["corners"]) == 15, (name, len(rep["corners"]))
    bad = [c["corner"] for c in rep["corners"] if c["timing_status"] != "constrained"]
    assert not bad, (name, bad)
    print(f"{name}: 15/15 constrained, "
          f"{sum(1 for c in rep['corners'] if c['worst_slack_ns'] < 0)} setup-failing corners")

spef = (root / "logic_tile_routed.spef").read_text().splitlines()
assert sum(1 for l in spef if l.startswith("*D_NET")) == 369, "SPEF *D_NET count"
assert '*VERSION "0.9.2"' in spef, "SPEF was not written by the pinned klt"

cmp_ = json.loads((root / "comparison.json").read_text())
assert cmp_["control_identical_to_committed_all_corners"], \
    "the control re-run does not reproduce the committed record; the engine differs"
ln = json.loads((root / "lost-nets.json").read_text())
assert ln["count"] == 36 and ln["full_spef_dnet_count"] == 369, (ln["count"], ln["full_spef_dnet_count"])
assert ln["same_total_cap_on_common_dnets"], "the 333 common *D_NET totals moved"
rw = json.loads((root / "reader-warnings.json").read_text())
for corner, c in rw["full"]["per_corner"].items():
    assert "error" not in c, (corner, c)
    assert sum(c["by_code"].values()) == 0, (corner, c["by_code"])
for corner, c in rw["control"]["per_corner"].items():
    assert c.get("report_reader_warning_count") == c.get("log_sta_total") == 1037, (corner, c)
ac = json.loads((root / "annotation-check.json").read_text())
assert ac["committed_pair"]["passed"] is False
assert ac["reextracted_pair"]["passed"] is True
PY

# --- 7. drop the per-request klt scratch so the record dir collects clean -----
rm -rf "$rel/.klt"
echo "run: all records written; item5-24um/ untouched"
