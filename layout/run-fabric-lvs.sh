#!/usr/bin/env bash
# Gate-level LVS of the assembled 2x2 fabric against rtl/fabric_2x2.v (issue #352).
#
#   layout/run-fabric-lvs.sh           # regenerate layout/records/fabric-lvs/
#   layout/run-fabric-lvs.sh --check   # fail if any committed file there is stale
#
# Chain: fabric_2x2.gds -> (klt extract) extract.spice, extract.json
#        rtl/fabric_2x2.v + as-built tile netlist -> <case>.reference.v
#        <case>.request.json -> (klt lvs) <case>.lvs.json
# The layout side is pre-extracted because the pin anchors must name one of the
# four nets that share each tile label; only the SPICE netlist spells them apart
# (cfg[0], cfg[0]$1, ...). See layout/README.md, "Fabric LVS".
#
# Cases, with the verdict each must have:
#   rtl       mismatch  clk shared, as in the RTL (the layout routes no common clock)
#   splitclk  match     one clk port per tile, otherwise the same
#   nc-swap   mismatch  negative control: two tracks exchanged on one seam
#   nc-open   mismatch  negative control: one seam connection removed
#
# Needs yosys (elaborates the RTL), and the pinned PDK (flow/setup-pdk.sh) for
# the library pin order when regenerating. Single local compares, not a grid.
set -euo pipefail

root="$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)"
cd "$root"
source "$root/flow/klt.sh"

dir=layout/records/fabric-lvs
gen=(python3 -I layout/make-fabric-reference.py "$root")
cases=(rtl:mismatch splitclk:match nc-swap:mismatch nc-open:mismatch)
declare -A flags=([rtl]="" [splitclk]="--split-clk"
  [nc-swap]="--split-clk --mutate swap" [nc-open]="--split-clk --mutate open")

verdict() { # $1 = case, $2 = expected
  local got
  got="$(jq -r .status "$dir/$1.lvs.json")"
  echo "$1: status=$got (expected $2)"
  [[ "$got" == "$2" ]]
}

netlist_bound() { # the netlist on disk is the one the extract report wrote
  [[ "$(sha256sum "$dir/extract.spice" | cut -d' ' -f1)" == "$(jq -r .netlist_sha256 "$dir/extract.json")" ]]
}

rc=0
if [[ "${1:-}" == "--check" ]]; then
  klt extract --check "$dir/extract.json" || rc=1
  netlist_bound || { echo "stale: $dir/extract.spice is not the netlist of $dir/extract.json" >&2; rc=1; }
  for entry in "${cases[@]}"; do
    c="${entry%:*}"
    # shellcheck disable=SC2086  # flags are words
    "${gen[@]}" ${flags[$c]} --check "$dir/$c.reference.v" || rc=1
    # shellcheck disable=SC2086
    "${gen[@]}" ${flags[$c]/--mutate */} --request "$dir/extract.json" "$dir/$c.reference.v" \
      --check "$dir/$c.request.json" || rc=1
    klt lvs --check "$dir/$c.lvs.json" || rc=1
    [[ "$(jq -r .environment.layout_sha256 "$dir/$c.lvs.json")" == "$(jq -r .netlist_sha256 "$dir/extract.json")" ]] \
      || { echo "stale: $dir/$c.lvs.json did not compare the current extract.spice" >&2; rc=1; }
    verdict "$c" "${entry#*:}" || rc=1
  done
  exit "$rc"
fi

source "$root/flow/pdk-root.sh"
pdk_init
source "$root/flow/report-paths.sh"
mkdir -p "$dir"

klt extract layout/fabric_2x2.gds --top fabric_2x2 --deck gf180mcu \
  --abstract-cells 'gf180mcu_fd_sc_mcu7t5v0__*' --def-net-names \
  -o "$dir/extract.spice" --format json > "$dir/extract.json"
report_path_rewrite "$root" "$PDK_ROOT" -- "$dir/extract.json"
netlist_bound

for entry in "${cases[@]}"; do
  c="${entry%:*}"
  # shellcheck disable=SC2086  # flags are words
  "${gen[@]}" ${flags[$c]} -o "$dir/$c.reference.v"
  # The controls run the splitclk request options: anchors come from the
  # unmutated connections.
  # shellcheck disable=SC2086
  "${gen[@]}" ${flags[$c]/--mutate */} --request "$dir/extract.json" "$dir/$c.reference.v" \
    -o "$dir/$c.request.json"
  klt lvs - --format json < "$dir/$c.request.json" > "$dir/$c.lvs.json" || [[ $? -eq 3 ]]
  report_path_rewrite "$root" "$PDK_ROOT" -- "$dir/$c.lvs.json"
  klt env-provenance scan "$dir/$c.lvs.json"
  verdict "$c" "${entry#*:}" || rc=1
done
klt env-provenance scan "$dir/extract.json"
exit "$rc"
