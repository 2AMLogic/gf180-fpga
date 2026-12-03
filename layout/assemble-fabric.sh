#!/usr/bin/env bash
# Assemble the 2x2 demonstration fabric (spec row 7) from the routed tile.
#
#   layout/assemble-fabric.sh          # rewrite layout/fabric_2x2.gds and layout/records/fabric-2x2.json
#   layout/assemble-fabric.sh --check  # rebuild into scratch; compare stream SHA-256 and record with the committed ones
#
# Needs no PDK: the assembly only re-instantiates the committed tile stream.
# Runs on the pinned klt interpreter (flow/klt.sh) so the KLayout engine is
# the one every other layout record was made with. Run from anywhere.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(git -C "$here" rev-parse --show-toplevel)"
source "$root/flow/klt.sh" || exit 2
kbin="$(klt_bin_dir)" || exit 1

if [[ "${1:-}" == "--check" ]]; then
  PATH="$kbin:$PATH" "$kbin/python" -I "$root/layout/assemble-fabric.py" --check "$root" \
    layout/logic_tile_routed.gds layout/fabric_2x2.gds layout/records/fabric-2x2.json \
    layout/.klt/assemble/fabric_2x2.gds
  exit $?
fi

PATH="$kbin:$PATH" "$kbin/python" -I "$root/layout/assemble-fabric.py" "$root" \
  layout/logic_tile_routed.gds layout/fabric_2x2.gds layout/records/fabric-2x2.json
