#!/usr/bin/env bash
# Check a Step B 9-track route in the scratch tree produced by item5-stepa/run.sh.
# Usage: run-physical.sh REPLAY_TREE [RUN], RUN = 9t-228x28 (default) or 9t-388-launch2.
set -euo pipefail
repo="$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)"
cd "${1:?usage: run-physical.sh REPLAY_TREE [RUN]}"
source "$repo/flow/klt.sh"
source "$repo/flow/pdk-root.sh"
pdk_init

step=measurements/item5-stepb
run=${2:-9t-228x28}
case $run in
  9t-228x28|9t-388-launch2) ;;
  *) echo "no physical check inputs for run $run" >&2; exit 2 ;;
esac
top=logic_tile_routed_3stage
work=$step/work/$run
reports=$step/reports/$run
out=$reports/physical
gds=$work/$top.gds
request=$step/requests/par-$run.request.json
mkdir -p "$out"

# Bind the checks to the route whose extracted timing is reported in Step B.
cmp "$request" "$repo/$request"
# The request names its mapped input relative to requests/.
mapped=$step/requests/$(jq -er .netlist "$request")
cmp "$mapped" "$repo/$mapped"
cmp "$work/$top.def" "$repo/$work/$top.def"
cmp "$work/$top.v" "$repo/$work/$top.v"
sha() { sha256sum "$1" | cut -d' ' -f1; }
expected=$(gzip -cd "$repo/$reports/extract.report.json.gz" | jq -er '.provenance.input.content_hash')
[[ "sha256:$(sha "$gds")" == "$expected" ]] || { echo "replayed GDS differs from extraction input" >&2; exit 1; }
cmp <(jq '[.engine_version,.pin_abutment]' "$reports/par.json") \
    <(jq '[.engine_version,.pin_abutment]' "$repo/$reports/par.json")
jq --arg request "$(sha "$request")" --arg def "$(sha "$work/$top.def")" \
   --arg netlist "$(sha "$work/$top.v")" --arg mapped "$(sha "$mapped")" --arg gds "$(sha "$gds")" \
   '{engine, engine_version, seed, request_sha256: $request, mapped_netlist_sha256: $mapped, def_sha256: $def,
     netlist_sha256: $netlist, gds_sha256: $gds,
     pin_abutment: [.pin_abutment[] | select(.entries == [0,1] or .entries == [2,3]
                                         or .entries == [4,5] or .entries == [6,7])]}' \
   "$reports/par.json" > "$out/replay.json"
jq -e '.pin_abutment | length == 4 and all(.[];
    .aligned and (.pairs | length == 4 and all(.[]; .aligned and .delta_um == 0)))' \
    "$out/replay.json" >/dev/null

klt drc "$gds" --top "$top" --engine curated --deck gf180mcu --pdk gf180mcuD \
    --pdk-root "$PDK_ROOT" --format json > "$out/drc.json"
tap=(tap-distance "$gds" --top "$top" --max-distance-um 15 --format json)
klt "${tap[@]}" --subject '22/0 & 31/0 & 21/0' --taps '22/0 & 32/0 & 21/0' \
    --island '21/0' > "$out/tap-nwell.json"
klt "${tap[@]}" --subject '22/0 & 32/0 - 21/0' --taps '22/0 & 31/0 - 21/0' > "$out/tap-psub.json"

"$(klt_bin_dir)/python" -I "$repo/$step/prepare-physical.py" "$run"
spec=$step/requests/erc-$run.spec.json
cmp "$spec" "$repo/$spec"
"$repo/layout/run-erc.sh" "$gds" "$top" "$spec" "$out/erc.json"

lvs=$repo/$step/requests/lvs-$run.request.json
"$repo/layout/run-lvs.sh" "$lvs" "$out/lvs.json"
jq -e '.status == "match" and .power_connectivity.status == "match"
    and .power_connectivity.unchecked_expected_pins == []' "$out/lvs.json" >/dev/null
jq --arg file "$work/cut-vdd.gds" '.layout.file = $file' "$lvs" > "$work/cut-vdd.request.json"
"$repo/layout/run-lvs.sh" "$work/cut-vdd.request.json" "$out/cut-vdd.lvs.json"
jq -e '.status == "match" and (.power_connectivity | .status == "mismatch" and any(.findings[];
    .rule == "power.unexpected_pin_net" and .pin == "VDD" and .expected_net == "VDD"
    and any(.nets[]; .instance_count > 0 and .net != "VDD")))' "$out/cut-vdd.lvs.json" >/dev/null
gzip -nf -9 "$out/lvs.json" "$out/cut-vdd.lvs.json"
