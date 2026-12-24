#!/usr/bin/env bash
# Re-measure T1 item 5 on the committed 24 um-pitch routed stream (issue #160,
# measurement carve-out from #27). Produces, in this directory:
#
#   extract.report.json + logic_tile_routed.spef   klt extract --parasitics
#                                                   --spef --def-net-names
#                                                   --def-net-connections
#                                                   --def-pins (added by
#                                                   #347; see below)
#   sta-lef-only.report.json                        klt sta, 15 corners,
#                                                   from the committed request
#   sta-spef.report.json                            klt sta, 15 corners, SPEF,
#                                                   from the committed request
#   sta-noncfg-{lef-only,spef}.{request,report}.json  diagnostic runs (only
#                                                   the graded failing corners)
#                                                   with constraints
#                                                   .false_path_from over every
#                                                   cfg[*] input port, so the
#                                                   reported worst path per
#                                                   corner is the worst path
#                                                   NOT starting at a cfg port
#                                                   (issue #160 step 6, via
#                                                   klt 0.9.0's own
#                                                   false_path_from field --
#                                                   klt#2968; the graded runs
#                                                   carry no exclusion).
#
# The committed records in this directory were produced by this script WITHOUT
# --def-pins (klt 0.9.0, checkout 674e448): that extract wrote every labelled
# net as a top-level *PORTS entry and gave the 36 slice nets whose DEF name
# contains a '.' their SPICE-safe name, so OpenSTA annotated 333 of 369 nets
# (issue #347). The script now passes --def-pins, which annotates all 369; a
# re-run here would therefore NOT reproduce the committed SPEF or sta-spef
# report byte for byte. The record produced with the flag is
# measurements/item5-24um-fullspef/ (its own run.sh); these records stay as
# recorded (manifests/gf180-fpga.json cites the two graded reports, and
# measurements/item7/inputs.sha256 pins the SPEF).
#
# The pre-registered constraints (comment on #27, 2026-11-05) are copied
# byte-identically by the two committed sta-*.request.json records: 20 ns
# period on clk, I/O delays 0, ideal clock, all 15 gf180mcu_fd_sc_mcu7t5v0
# corners. Nothing here tunes or relaxes them.
#
# Designed to run as a repo-script job on the batch fleet's heavy image
# (repo-script-submit.py --wait-for-capacity 600), which carries OpenROAD and
# the gf180mcuD PDK at the pinned open_pdks revision; it also runs as-is on a
# dispatch worker with the PDK installed (flow/setup-pdk.sh). The klt pin
# (flow/pdk.json: klayout-tools==0.9.0, klayout==0.30.12) is forced here via
# flow/klt.sh (uvx) or, when uv is absent, a throwaway venv -- the image's own
# klt is never used. Do not bump the pin here (#102 owns that decision).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$here/../.."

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
# bootstrap into a run-local store (the gf180-parasynth route_rerun.py pattern:
# the deployed heavy AMI resolves no PDK_ROOT, and pdk_revision_ok in
# flow/pdk-root.sh demands all four gf180mcu variants while an image ships a
# subset -- so this checks exactly what these runs consume: gf180mcuD at the
# pinned open_pdks revision with the mcu7t5v0 library, then falls back to
# `ciel enable` with the repo's own pin. The reports themselves record
# provenance.pdk.version.)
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

# --- 1. extract: committed GDS -> SPEF (2026-11-05 options + --def-pins) ----
# --def-pins (issue #347): without it klt promotes every labelled net to a
# top-level port and renames the 36 dotted slice nets, and OpenSTA discards
# their *D_NET blocks and every *CAP row that names a promoted port.
scratch="$(mktemp -d)"
klt extract layout/logic_tile_routed.gds \
  --deck gf180mcu \
  --pdk gf180mcuD --pdk-root "$PDK_ROOT" \
  --parasitics --spef measurements/item5-24um/logic_tile_routed.spef \
  --def-net-names --def-net-connections layout/logic_tile_routed.def \
  --def-pins layout/logic_tile_routed.def \
  -o "$scratch/logic_tile_routed.sp" \
  --format json > measurements/item5-24um/extract.report.json
rm -rf "$scratch"
echo "extract: $(jq -r .status measurements/item5-24um/extract.report.json), $(jq -r '.parasitics.nets | length' measurements/item5-24um/extract.report.json) parasitic nets"

# --- 2. graded 15-corner STA, LEF-only then SPEF ------------------------------
for run in lef-only spef; do
  klt sta "measurements/item5-24um/sta-$run.request.json" \
    --pdk gf180mcuD --pdk-root "$PDK_ROOT" \
    --format json > "measurements/item5-24um/sta-$run.report.json"
  echo "sta $run: $(jq -r .status measurements/item5-24um/sta-$run.report.json), $(jq -r '[.corners[] | select(.setup_violation_count > 0)] | length' measurements/item5-24um/sta-$run.report.json) setup-failing corners"
done

# --- 3. diagnostic non-cfg runs over the graded failing corners ---------------
python3 - <<'PY'
import json
from pathlib import Path

root = Path("measurements/item5-24um")

# every cfg[*] INPUT port, read from the committed DEF's PINS section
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

for run in ("lef-only", "spef"):
    graded = json.loads((root / f"sta-{run}.report.json").read_text())
    failing = [
        c["corner"] for c in graded["corners"]
        if c.get("setup_violation_count", 0) > 0
        or (c.get("worst_slack_ns") is not None and c["worst_slack_ns"] < 0)
    ]
    req_path = root / f"sta-noncfg-{run}.request.json"
    if not failing:
        req_path.unlink(missing_ok=True)
        (root / f"sta-noncfg-{run}.report.json").unlink(missing_ok=True)
        print(f"noncfg {run}: no failing corner, no diagnostic run")
        continue
    req = json.loads((root / f"sta-{run}.request.json").read_text())
    req["pdk"]["corners"] = failing
    req["constraints"]["false_path_from"] = cfg
    req_path.write_text(json.dumps(req, indent=2) + "\n")
    print(f"noncfg {run}: {len(cfg)} cfg ports false-pathed, corners {failing}")
PY
for run in lef-only spef; do
  req="measurements/item5-24um/sta-noncfg-$run.request.json"
  [[ -f "$req" ]] || continue
  klt sta "$req" --pdk gf180mcuD --pdk-root "$PDK_ROOT" \
    --format json > "measurements/item5-24um/sta-noncfg-$run.report.json"
  echo "sta noncfg $run: done"
done

# --- 4. assertions: status, corner census, stream binding ---------------------
python3 - <<'PY'
import hashlib, json
from pathlib import Path

def sha(p):
    return "sha256:" + hashlib.sha256(Path(p).read_bytes()).hexdigest()

root = Path("measurements/item5-24um")
gds, deff = sha("layout/logic_tile_routed.gds"), sha("layout/logic_tile_routed.def")

ex = json.loads((root / "extract.report.json").read_text())
assert ex["provenance"]["input"]["content_hash"] == gds, \
    "extract report is not bound to the committed GDS"

for name in ("sta-lef-only.report.json", "sta-spef.report.json"):
    rep = json.loads((root / name).read_text())
    assert rep["status"] == "ok", (name, rep["status"])
    assert rep["provenance"]["input"]["content_hash"] == deff, \
        f"{name} is not bound to the committed DEF"
    assert len(rep["corners"]) == 15, (name, len(rep["corners"]))
    bad = [c["corner"] for c in rep["corners"] if c["timing_status"] != "constrained"]
    assert not bad, (name, bad)
    failing = [
        (c["corner"], c["worst_slack_ns"]) for c in rep["corners"]
        if c.get("setup_violation_count", 0) > 0 or c["worst_slack_ns"] < 0
    ]
    print(f"{name}: 15/15 constrained, {len(failing)} setup-failing corners")
    for corner, wns in failing:
        print(f"  {corner}: worst_slack_ns {wns}")

for name in ("sta-noncfg-lef-only.report.json", "sta-noncfg-spef.report.json"):
    p = root / name
    if not p.is_file():
        continue
    rep = json.loads(p.read_text())
    assert rep["status"] == "ok", (name, rep["status"])
    assert rep["provenance"]["input"]["content_hash"] == deff, name
    for c in rep["corners"]:
        assert not c["worst_setup_path"]["startpoint"].startswith("cfg["), \
            (name, c["corner"], c["worst_setup_path"]["startpoint"])
        print(f"noncfg {name} {c['corner']}: worst non-cfg path "
              f"{c['worst_setup_path']['startpoint']} -> {c['worst_setup_path']['endpoint']}"
              f" slack {c['worst_setup_path']['slack_ns']}")
PY

# --- 4b. no net without parasitics: the record cannot be partial (issue #347) --
annotation_reports=()
for r in measurements/item5-24um/sta-spef.report.json \
         measurements/item5-24um/sta-noncfg-spef.report.json; do
  if [[ -f "$r" ]]; then annotation_reports+=(--report "$r"); fi
done
python3 -I measurements/check_spef_annotation.py \
  --def layout/logic_tile_routed.def \
  --spef measurements/item5-24um/logic_tile_routed.spef "${annotation_reports[@]}"

# --- 5. drop the per-request klt scratch so the record dir collects clean -----
rm -rf measurements/item5-24um/.klt
echo "run-fleet: all records written"
