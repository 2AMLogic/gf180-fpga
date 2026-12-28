#!/usr/bin/env bash
# ADR-0007 Step A evaluation (issue #346): build and time the two-stage
# pipelined tile rtl/stepa/logic_tile_routed_2stage.v. Evidence-only: nothing
# under layout/, flow/ or rtl/common/ is written and the committed tile,
# spec and signoff manifest do not change.
#
# Produces, in a scratch tree laid out like this repo, under
# measurements/item5-stepa/:
#
#   reports/<lib>/synth.json                   synthesis record
#   reports/<run>/par.json                     the P&R record
#   reports/<run>/sta-lef-only.report.json     graded 15-corner STA, no parasitics
#   reports/<run>/extract.report.json          klt extract --parasitics --spef
#   reports/<run>/logic_tile_routed_2stage.spef
#                                             (Step B, whose tile directory carries
#                                             rewrite-spef-names.py: that file with its
#                                             hierarchical bus-bit names in the DEF
#                                             spelling, klt's own as *.klt-0.9.2.spef
#                                             beside it, both hashed in spef-names.json)
#   reports/<run>/sta-spef.report.json         graded 15-corner STA with that SPEF
#   reports/<run>/anatomy/sta-<corner>.report.json
#                                             one corner at 20 ns with the SPEF;
#     worst-setup-path-<corner>-{lef,spef}.txt klt's own worst-path blocks, verbatim
#     stages-<corner>-{lef,spef}.txt           the worst path per pipeline stage
#                                             (anatomy.tcl), without and with
#                                             read_spef
#   work/<lib>/logic_tile_routed_2stage_synth.v
#                                             the synthesized netlist the P&R
#                                             requests name (pinned by
#                                             netlist_sha256 in synth.json);
#                                             committed
#   work/<run>/*                               scratch artifacts (routed
#                                             DEF/GDS, klt engine logs) --
#                                             never committed
#
# <lib> is 7t or 9t for the two-stage tile of issue #346, 7tb or 9tb for the
# three-stage Step B tile of issue #373 (rtl/stepb/, whose records, requests
# and anatomy.tcl live under measurements/item5-stepb/ -- this one script
# builds both tiles); <run> is <lib>-<floorplan> (7t-190x27, 9t-205x25: the
# site columns x rows of the core), naming requests/par-<run>.request.json.
# A Step A repair variant of issue #373 appends its knobs to the run name
# (7t-190x27-p18: repair period 18 ns; the request records them).
#
# The flow is the one ADR-0007 Step A names: synthesis at ss_125C_1v62 with
# clock_period_ns 20, and P&R at ss_125C_1v62 with input_delay_ns 0 and
# output_delay_ns 0 (the `v5` shape of measurements/item5-timing-iteration),
# so repair_timing sees the output and register paths. The graded STA requests
# are byte-identical to measurements/item5-24um/sta-lef-only.request.json
# except for the def and library they name -- the pre-registered constraint
# set: 20 ns on clk, I/O delays 0, ideal clock, all 15 shipped corners, no
# false_path_from. Every run is one local, serial OpenROAD invocation.
#
# Usage (from anywhere in the repo checkout):
#   measurements/item5-stepa/run.sh TREE PHASE RUN [ARG]
#     TREE  scratch tree to build (re-created on first use)
#     PHASE synth | par | sta | spef | anatomy | stages
#     RUN   <lib> for synth, <lib>-<floorplan> for the rest
#   synth LIB            requests/synth-LIB.request.json -> work/LIB/
#   size LIB             work/LIB/<top>_synth.v upsized by size-output-drivers.py
#                        (the BEL-output cones' final two drivers) ->
#                        work/LIB/<top>_synth_sized.v, pinned in
#                        reports/LIB/synth-sized.json (issue #373)
#   par RUN NCOLS NROWS [KEY=VALUE ...]
#                        makes requests/par-RUN.request.json (make-par-request.py)
#                        and routes work/LIB/'s netlist -> work/RUN/; SIZED=1 routes
#                        the sized netlist (needs `size` first); a KEY=VALUE
#                        (SEED=, PERIOD_NS=, PLACEMENT_DENSITY=,
#                        INTERCONNECT_CORNER=, MAX_FANOUT=) is a repair
#                        variant of issue #373, recorded in the request
#   sta RUN              15 corners, LEF-only, over work/RUN/'s routed DEF
#   spef RUN             extract + 15 corners with the SPEF
#   anatomy RUN [CORNER] CORNER (default ss_125C_1v62) with the SPEF
#   stages RUN [CORNER]  the same script header re-played under OpenROAD with
#                        anatomy.tcl: worst path per stage, LEF and SPEF
#
# The pinned klt (flow/pdk.json) is forced via flow/klt.sh (uvx) or a
# throwaway venv; the host klt is never used.
set -euo pipefail

src_here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TREE="${1:?usage: run.sh TREE PHASE RUN [ARG]}"
PHASE="${2:?usage: run.sh TREE PHASE RUN [ARG]}"
RUN="${3:?usage: run.sh TREE PHASE RUN [ARG]}"
ARG="${4:-}"
ARG2="${5:-}"

# the tile a run name selects: 7tb / 9tb build the three-stage Step B tile
# (records under measurements/item5-stepb/), anything else the two-stage one
case "${RUN%%-*}" in
  7tb|9tb) here_rel="measurements/item5-stepb"; top="logic_tile_routed_3stage" ;;
  *)       here_rel="measurements/item5-stepa"; top="logic_tile_routed_2stage" ;;
esac
req_rel="$here_rel/requests"
tile_dir="$(cd "$src_here/.." && pwd)/${here_rel#measurements/}"

stamp() { date -u +"%Y-%m-%dT%H:%M:%SZ"; }
say() { echo "[$(stamp)] $*"; }

repo="$(git -C "$src_here" rev-parse --show-toplevel)"
source "$repo/flow/pdk-root.sh" || exit 2
pdk_init || exit 2
if command -v uvx >/dev/null 2>&1; then
  source "$repo/flow/klt.sh" || exit 2
else
  venv="$(mktemp -d)/klt-pin"
  python3 -m venv "$venv"
  "$venv/bin/pip" install --quiet "$(jq -er .klt_spec "$repo/flow/pdk.json")" "$(jq -er .klayout_spec "$repo/flow/pdk.json")"
  klt() { "$venv/bin/klt" "$@"; }
fi
klt --version
source "$repo/flow/report-paths.sh" || exit 2

# --- scratch tree: this repo's shape, git-init so klt records repo-relative
# paths exactly like the committed records do (the run-synth.sh discipline).
# rtl is a symlink so the vendored sources stay byte-identical to the pin.
if [[ ! -d "$TREE/.git" ]]; then
  rm -rf "$TREE"
  mkdir -p "$TREE"/{flow/tile/netlist,layout,"$here_rel"/{reports,work}}
  cd "$TREE"
  git init -q .
  git config user.email run-stepa@example.invalid
  git config user.name run-stepa
  ln -s "$repo/rtl" rtl
else
  cd "$TREE"
fi
scratch_repo="$(git rev-parse --show-toplevel)"
# overlay the request documents over the tree's requests/ (never delete:
# phases generate requests there)
mkdir -p "$req_rel"
cp -r "$tile_dir/requests/." "$req_rel/"
git add -A >/dev/null

sta_flags=(--pdk gf180mcuD --pdk-root "$PDK_ROOT" --format json)

clear_req_klt() {
  chmod -R u+w "$req_rel/.klt" 2>/dev/null || true
  rm -rf "$req_rel/.klt"
}

keep_klt() {  # keep_klt NAME STEP -- preserve klt's engine logs under work/
  local name="$1" step="$2"
  if [[ -d "$req_rel/.klt" ]]; then
    chmod -R u+w "$here_rel/work/$name/klt/$step" 2>/dev/null || true
    rm -rf "$here_rel/work/$name/klt/$step"
    mkdir -p "$here_rel/work/$name/klt/$step"
    cp -r "$req_rel/.klt/." "$here_rel/work/$name/klt/$step/"
    chmod -R u+w "$here_rel/work/$name/klt/$step"
    rm -rf "$req_rel/.klt"
  fi
}

fixup() {
  report_path_rewrite "$scratch_repo" "$PDK_ROOT" -- "$1"
}

# the library a run name starts with (7t, 9t, 7t-big, ...)
lib_of() { echo "${1%%-*}"; }

cell_lib_of() {
  case "$(lib_of "$1")" in
    7t|7tb) echo gf180mcu_fd_sc_mcu7t5v0 ;;
    9t|9tb) echo gf180mcu_fd_sc_mcu9t5v0 ;;
    *) echo "::error::unknown library for run $1" >&2; return 2 ;;
  esac
}

make_sta_request() {  # make_sta_request RUN OUT [SPEF] [CORNER]
  local run="$1" out="$2" spef="${3:-}" corner="${4:-}"
  python3 - "$run" "$out" "$spef" "$corner" "$(cell_lib_of "$run")" "$top" \
    "$repo/measurements/item5-24um/sta-lef-only.request.json" <<'PY'
import json, sys
from pathlib import Path
run, out, spef, corner, lib, top, graded_path = sys.argv[1:8]
graded = json.loads(Path(graded_path).read_text())
req = {
    "schema": graded["schema"],
    "def": f"../work/{run}/{top}.def",
    "hdl_toplevel": top,
    "pdk": {"cell_library": lib, "corners": graded["pdk"]["corners"]},
    "constraints": graded["constraints"],
    "geometry_source": graded["geometry_source"],
}
if spef:
    req["spef"] = f"../reports/{run}/{top}.spef"
if corner:
    req["pdk"]["corners"] = [corner]
Path(out).write_text(json.dumps(req, indent=2) + "\n")
print(f"sta request: {out}")
PY
}

run_sta() {  # run_sta RUN NAME REQUEST OUT_NAME
  local run="$1" name="$2" request="$3" out_name="$4"
  say "sta $name ($out_name)"
  clear_req_klt
  mkdir -p "$here_rel/reports/$run/anatomy"
  klt sta "$request" "${sta_flags[@]}" > "$here_rel/reports/$run/anatomy/$out_name"
  jq -er '.status' "$here_rel/reports/$run/anatomy/$out_name" >/dev/null
  fixup "$here_rel/reports/$run/anatomy/$out_name"
  keep_klt "$run" "$name"
}

case "$PHASE" in
  synth)
    say "synthesize $RUN"
    clear_req_klt
    mkdir -p "$here_rel/reports/$RUN" "$here_rel/work/$RUN"
    klt synthesize --format json "$req_rel/synth-$RUN.request.json" > "$here_rel/reports/$RUN/synth.json"
    jq -er '.status' "$here_rel/reports/$RUN/synth.json" >/dev/null
    fixup "$here_rel/reports/$RUN/synth.json"
    net="$(ls -t "$req_rel"/.klt/synthesize/run-*/"${top}_synth.v" | head -n1)"
    cp "$net" "$here_rel/work/$RUN/${top}_synth.v"
    keep_klt "$RUN" synthesize
    ;;
  size)
    say "size output drivers $RUN"
    in="$here_rel/work/$RUN/${top}_synth.v"
    [[ -f "$in" ]] || { echo "::error::no synthesized netlist $in; run the synth phase first" >&2; exit 2; }
    out="$here_rel/work/$RUN/${top}_synth_sized.v"
    python3 "$src_here/size-output-drivers.py" "$in" "$out"
    jq -n --arg source "$in" --arg source_sha256 "$(sha256sum "$in" | cut -d' ' -f1)" \
      --arg netlist "$out" --arg netlist_sha256 "$(sha256sum "$out" | cut -d' ' -f1)" \
      '{source: $source, source_sha256: $source_sha256, netlist: $netlist,
        netlist_sha256: $netlist_sha256, script: "measurements/item5-stepa/size-output-drivers.py",
        upsized: {aoi21_1_to_aoi21_2: 16, nor2_1_to_nor2_2: 16}}' \
      > "$here_rel/reports/$RUN/synth-sized.json"
    ;;
  par)
    if [[ -n "$ARG" ]]; then
      # KEY=VALUE overrides after NCOLS NROWS (SEED, PERIOD_NS,
      # PLACEMENT_DENSITY; make-par-request.py) name the repair variants of
      # issue #373; without one the request is the issue #346 baseline's.
      netlist="../work/$(lib_of "$RUN")/${top}_synth.v"
      for kv in "${@:6}"; do
        if [[ "$kv" == "SIZED=1" ]]; then netlist="../work/$(lib_of "$RUN")/${top}_synth_sized.v"; fi
      done
      python3 "$src_here/make-par-request.py" "$req_rel/par-$RUN.request.json" \
        "$netlist" "$(lib_of "$RUN")" "$ARG" "$ARG2" 24 $(printf '%s\n' "${@:6}" | grep -v '^SIZED=' || true)
    fi
    say "place-and-route $RUN"
    clear_req_klt
    mkdir -p "$here_rel/reports/$RUN" "$here_rel/work/$RUN"
    klt place-and-route --format json "$req_rel/par-$RUN.request.json" \
      > "$here_rel/reports/$RUN/par.json" 2> "$here_rel/reports/$RUN/par.stderr.txt" || true
    # A failed run reports its error as JSON on stderr: keep that as the record.
    if ! jq -e '.status == "ok"' "$here_rel/reports/$RUN/par.json" >/dev/null 2>&1; then
      if jq -e . "$here_rel/reports/$RUN/par.stderr.txt" >/dev/null 2>&1; then
        mv "$here_rel/reports/$RUN/par.stderr.txt" "$here_rel/reports/$RUN/par.json"
      fi
      fixup "$here_rel/reports/$RUN/par.json"
      echo "::error::place-and-route $RUN did not complete, see reports/$RUN/par.json" >&2
      exit 1
    fi
    rm -f "$here_rel/reports/$RUN/par.stderr.txt"
    fixup "$here_rel/reports/$RUN/par.json"
    out="$req_rel/.klt/place-and-route"
    cp "$out/$top.def" "$here_rel/work/$RUN/$top.def"
    cp "$out/$top.gds" "$here_rel/work/$RUN/$top.gds"
    cp "$out/$top.v"   "$here_rel/work/$RUN/$top.v" 2>/dev/null || true
    keep_klt "$RUN" place-and-route
    ;;
  sta)
    make_sta_request "$RUN" "$req_rel/sta-$RUN.request.json"
    clear_req_klt
    klt sta "$req_rel/sta-$RUN.request.json" "${sta_flags[@]}" > "$here_rel/reports/$RUN/sta-lef-only.report.json"
    jq -er '.status' "$here_rel/reports/$RUN/sta-lef-only.report.json" >/dev/null
    fixup "$here_rel/reports/$RUN/sta-lef-only.report.json"
    keep_klt "$RUN" sta
    ;;
  spef)
    say "extract $RUN"
    clear_req_klt
    scratch_sp="$(mktemp -d)/${top}.sp"
    klt extract "$here_rel/work/$RUN/$top.gds" \
      --deck gf180mcu --pdk gf180mcuD --pdk-root "$PDK_ROOT" \
      --parasitics --spef "$here_rel/reports/$RUN/$top.spef" \
      --def-net-names --def-net-connections "$here_rel/work/$RUN/$top.def" \
      --def-pins "$here_rel/work/$RUN/$top.def" \
      -o "$scratch_sp" --format json > "$here_rel/reports/$RUN/extract.report.json"
    rm -rf "$(dirname "$scratch_sp")"
    jq -er '.status' "$here_rel/reports/$RUN/extract.report.json" >/dev/null
    fixup "$here_rel/reports/$RUN/extract.report.json"
    keep_klt "$RUN" extract
    # klt 0.9.2 spells a hierarchical bus-bit net so that OpenSTA's SPEF reader
    # drops it (STA-1650); a tile directory may carry rewrite-spef-names.py,
    # which puts those names into the DEF's spelling. klt's own file is kept
    # beside the rewritten one and both hashes recorded (issue #373).
    if [[ -f "$tile_dir/rewrite-spef-names.py" ]]; then
      spef="$here_rel/reports/$RUN/$top.spef"
      mv "$spef" "$here_rel/reports/$RUN/$top.klt-0.9.2.spef"
      python3 "$tile_dir/rewrite-spef-names.py" "$here_rel/reports/$RUN/$top.klt-0.9.2.spef" "$spef"
      jq -n --arg klt "$here_rel/reports/$RUN/$top.klt-0.9.2.spef" \
        --arg klt_sha256 "$(sha256sum "$here_rel/reports/$RUN/$top.klt-0.9.2.spef" | cut -d' ' -f1)" \
        --arg spef "$spef" --arg spef_sha256 "$(sha256sum "$spef" | cut -d' ' -f1)" \
        --arg script "measurements/${here_rel#measurements/}/rewrite-spef-names.py" \
        '{klt_spef: $klt, klt_spef_sha256: $klt_sha256, spef: $spef, spef_sha256: $spef_sha256,
          script: $script, klt_version: "0.9.2",
          reason: "hierarchical bus-bit net names the SPEF reader does not resolve (STA-1650)"}' \
        > "$here_rel/reports/$RUN/spef-names.json"
    fi
    make_sta_request "$RUN" "$req_rel/sta-$RUN-spef.request.json" spef
    say "sta $RUN spef"
    clear_req_klt
    klt sta "$req_rel/sta-$RUN-spef.request.json" "${sta_flags[@]}" \
      > "$here_rel/reports/$RUN/sta-spef.report.json"
    jq -er '.status' "$here_rel/reports/$RUN/sta-spef.report.json" >/dev/null
    fixup "$here_rel/reports/$RUN/sta-spef.report.json"
    keep_klt "$RUN" sta-spef
    ;;
  anatomy)
    # CORNER (default ss_125C_1v62) with the SPEF: klt's own worst-path blocks
    corner="${ARG:-ss_125C_1v62}"
    make_sta_request "$RUN" "$req_rel/sta-$RUN-anatomy-$corner.request.json" spef "$corner"
    run_sta "$RUN" "anatomy-$corner" "$req_rel/sta-$RUN-anatomy-$corner.request.json" "sta-$corner.report.json"
    # transcribe klt's own report_checks worst-path blocks (pre- and
    # post-read_spef) from the preserved engine stdout, verbatim
    so="$(find "$here_rel/work/$RUN/klt/anatomy-$corner" -path '*openroad-logs/*/stdout.log' | head -n1)"
    awk '/KLT_STA_DELAY_PRE_BEGIN/,/KLT_STA_DELAY_PRE_END/{print}' "$so" \
      > "$here_rel/reports/$RUN/anatomy/worst-setup-path-$corner-lef.txt"
    awk '/KLT_STA_DELAY_POST_BEGIN/,/KLT_STA_DELAY_POST_END/{print}' "$so" \
      > "$here_rel/reports/$RUN/anatomy/worst-setup-path-$corner-spef.txt"
    grep -q '^Startpoint:' "$here_rel/reports/$RUN/anatomy/worst-setup-path-$corner-spef.txt"
    echo "anatomy blocks: $(grep -c 'Startpoint:' "$here_rel/reports/$RUN/anatomy/worst-setup-path-$corner-spef.txt") paths (spef)"
    ;;
  stages)
    # Re-play the header of klt's own generated single-corner script (LEF,
    # DEF, liberty, the pre-registered clock and I/O delays) under OpenROAD
    # with anatomy.tcl appended: the worst setup path of each pipeline stage
    # ADR-0007 names, once without (lef) and once with (spef) read_spef.
    corner="${ARG:-ss_125C_1v62}"
    tcl="$(find "$here_rel/work/$RUN/klt/anatomy-$corner" -name "sta_${top}__${corner}.tcl" | head -n1)"
    [[ -n "$tcl" && -f "$tcl" ]] || { echo "::error::no anatomy script for $corner under work/$RUN/klt/anatomy-$corner; run the anatomy phase first" >&2; exit 2; }
    for m in lef spef; do
      say "stages $RUN $corner ($m)"
      out="$here_rel/reports/$RUN/anatomy/stages-$corner-$m.txt"
      work="$(mktemp -d)"
      sed '/^set klt_spef_nets /q' "$tcl" > "$work/stages.tcl"
      if [[ "$m" == spef ]]; then
        echo "read_spef $scratch_repo/$here_rel/reports/$RUN/$top.spef" >> "$work/stages.tcl"
      fi
      cat "$tile_dir/anatomy.tcl" >> "$work/stages.tcl"
      ( cd "$(dirname "$tcl")" && openroad -exit -no_init "$work/stages.tcl" ) > "$work/raw.txt" 2>&1 || {
        echo "::error::openroad stages ($m) failed, see $work/raw.txt" >&2; cp "$work/raw.txt" "$out"; rm -rf "$work"; exit 1; }
      # The per-record SPEF reader warnings (the slice-internal nets, #347)
      # are counted and sampled in the klt STA report; dropped here so the
      # stage blocks stay readable. Their number is kept on a line of its own.
      nwarn="$(grep -c -E '^\[WARNING STA-[0-9]+\] .*\.spef line [0-9]+, ' "$work/raw.txt" || true)"
      { echo "KLT_STAGES_SPEF_READER_WARNINGS $nwarn"
        grep -v -E '^\[WARNING STA-[0-9]+\] .*\.spef line [0-9]+, ' "$work/raw.txt"; } \
        | report_path_rewrite "$scratch_repo" "$PDK_ROOT" > "$out"
      rm -rf "$work"
      grep -q 'KLT_STAGES_END' "$out" || { echo "::error::stages block missing in $out" >&2; exit 1; }
    done
    ;;
  *) echo "::error::unknown phase $PHASE" >&2; exit 2 ;;
esac
say "phase $PHASE $RUN done"
