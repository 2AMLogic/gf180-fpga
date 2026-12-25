#!/usr/bin/env bash
# Supply ERC of the assembled 2x2 fabric (issue #352).
#
#   layout/run-fabric-erc.sh           # regenerate the fabric spec and report
#   layout/run-fabric-erc.sh --check   # fail if the spec or report is stale
#
# The spec is layout/records/erc-supply-spec.json (the tile's) with four islands
# per supply and the asserted substrate boxes repeated at the four tile origins.
# Same klt options as layout/run-erc.sh, --deck gf180mcu included, so the
# substrate path between the supplies is evaluated rather than disclosed as
# undecidable. One local run; needs no PDK.
set -uo pipefail

root="$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)"
cd "$root" || exit 1
source "$root/flow/klt.sh" || exit 2
spec=layout/records/fabric-erc-supply-spec.json
report=layout/records/fabric-erc.json
gen=(python3 -I layout/make-fabric-reference.py "$root" --erc-spec)

if [[ "${1:-}" == "--check" ]]; then
  "${gen[@]}" --check "$spec" || exit 1
  klt erc --check "$report" || exit 1
  [[ "$(jq -r .erc_status "$report")" == "clean" ]]
  exit $?
fi

"${gen[@]}" -o "$spec" || exit 1
klt erc --validate-spec "$spec" > /dev/null || exit 1
klt erc layout/fabric_2x2.gds "$spec" --top fabric_2x2 \
  --deck gf180mcu --findings-only --compact --format json > "$report"
rc=$?
status="$(jq -r .erc_status "$report")"
echo "klt erc exit=$rc erc_status=$status (4 clean without --pdk, 3 violations)"
[[ "$status" == "clean" ]]
