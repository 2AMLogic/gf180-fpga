#!/usr/bin/env bash
# Place and route logic_tile_routed (ladder step 0: gf180mcu_fd_sc_mcu7t5v0,
# gf180mcuD, tt_025C_5v00) and pin the routed stream under layout/.
#
#   layout/run-par.sh           # regenerate par.json, run klt, write records
#   layout/run-par.sh --check   # klt place-and-route --check against the record,
#                               # then layout/rescale.sh --check on the stream
#
# The GDS that lands under layout/ is not the stream klt place-and-route
# wrote: that one sits at 0.0005 um (klayout-tools#11211) and the PDK's own
# deck requires 0.001 um (its DBU rule, issue #353), so layout/rescale.sh
# rescales it exactly as the last step and binds the two by hash in
# layout/records/rescale.json. The DEF and the netlist are copied as written.
#
# Single local run (not a grid). Run from anywhere; klt is invoked from the
# repo root because OpenROAD only mounts the invocation directory and the
# netlist lives under flow/.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(git -C "$here" rev-parse --show-toplevel)"
source "$root/flow/pdk-root.sh" || exit 2
pdk_init || exit 2
cd "$root" || exit 1
source "$root/flow/klt.sh" || exit 2
source "$root/flow/report-paths.sh" || exit 2

if [[ "${1:-}" == "--check" ]]; then
  klt place-and-route --check layout/records/step0-par.json layout/par.json || exit $?
  layout/rescale.sh --check layout/logic_tile_routed.gds layout/records/rescale.json
  exit $?
fi

# Tile core: 190 sites x 27 rows of the 7-track library (106.40 x 105.84 um).
# Last argument is power.tapcell.distance_um: the staggered tap-column spacing,
# about twice the worst-case Comp-to-tap distance it yields, so 24 um keeps the
# routed tile under the 15 um MV limit of comp.tap_distance.{nwell,psub}.mv.1
# (40 um gave 19.75 um measured and 46 DRC violations, issue #55).
python3 -I layout/make-request.py layout/par.json ../flow/tile/netlist/logic_tile_routed_synth.v \
  gf180mcu_fd_sc_mcu7t5v0 GF018hv5v_mcu_sc7 gf180mcu_7t_6M \
  0.56 3.92 190 27 24 || exit 1

rm -rf layout/.klt
mkdir -p layout/records
klt place-and-route --format json layout/par.json > layout/records/step0-par.json
rc=$?
echo "place-and-route exit=$rc"
[[ $rc -eq 0 ]] || exit $rc

out=layout/.klt/place-and-route
# rescale.sh also rewrites the stream bytes, so compare after it, not before.
# At the klt_spec pin place-and-route already writes the PDK unit, and a run that
# reproduces the committed stream must leave rescale.json alone: it records how
# that stream was derived from the 0.0005 um source retained in git, which a
# factor-1 rewrite would drop (issue #376).
layout/rescale.sh "$out/logic_tile_routed.gds" "$out/rescaled.gds" "$out/rescale.json" || exit $?
if cmp -s "$out/rescaled.gds" layout/logic_tile_routed.gds; then
  echo "run-par: the run reproduces layout/logic_tile_routed.gds; layout/records/rescale.json kept"
else
  layout/rescale.sh "$out/logic_tile_routed.gds" layout/logic_tile_routed.gds layout/records/rescale.json || exit $?
fi
cp "$out/logic_tile_routed.def" layout/logic_tile_routed.def
cp "$out/logic_tile_routed.v" layout/logic_tile_routed_routed.v

# Records are committed evidence: repo-relative paths, symbolic $PDK_ROOT.
report_path_rewrite "$root" "$PDK_ROOT" -- layout/records/step0-par.json
klt env-provenance scan layout/records/step0-par.json
