#!/usr/bin/env bash
# Supply ERC of the routed tile (T1 item 11, issue #30).
#
#   layout/run-erc.sh           # regenerate layout/records/erc.json
#   layout/run-erc.sh --check   # klt erc --check on the committed report
#   layout/run-erc.sh STREAM TOP SPEC REPORT  # paths relative to the caller's directory
#   layout/run-erc.sh --check REPORT
#
# The default run uses the repo root so the repo-relative layout/spec paths are the ones
# klt records and --check re-hashes. One local single-cell run (not a grid).
# Needs no PDK: the stackup is declared in layout/records/erc-supply-spec.json.
# --findings-only --compact: the supply, tie and floating-gate findings are the
# item 11 evidence; the antenna half is not graded here (erc_status is the
# verdict, the exit code is 4 on a clean run without --pdk).
# --deck gf180mcu (the curated deck, no PDK install): it names the PDK family,
# so klt evaluates whether VDD and VSS meet through the substrate
# (erc.supply_short.substrate). Without it that check is disclosed as
# `substrate_isolation_undecidable`, which `klt signoff` grades item 11
# `unmet` (klt 0.9.2; the retired 0.9.0 wording used to pass, issue #358).
set -uo pipefail

root="$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)"
source "$root/flow/klt.sh" || exit 2
stream=layout/logic_tile_routed.gds
top=logic_tile_routed
spec=layout/records/erc-supply-spec.json
report=layout/records/erc.json

if [[ $# -le 1 ]]; then
  cd "$root" || exit 1
fi
if [[ "${1:-}" == "--check" ]]; then
  [[ $# -le 2 ]] || exit 2
  klt erc --check "${2:-$report}"
  exit $?
elif [[ $# -eq 4 ]]; then
  stream=$1
  top=$2
  spec=$3
  report=$4
elif [[ $# -ne 0 ]]; then
  echo "usage: $0 [STREAM TOP SPEC REPORT | --check [REPORT]]" >&2
  exit 2
fi

klt erc --validate-spec "$spec" > /dev/null || exit 1
klt erc "$stream" "$spec" --top "$top" \
  --deck gf180mcu --findings-only --compact --format json > "$report"
rc=$?
# Only completed klt runs have an ERC verdict. A redirection failure can
# leave an earlier report at the destination.
case "$rc" in
  0|3|4) ;;
  *)
    echo "klt erc exit=$rc (could not generate $report)" >&2
    exit "$rc"
    ;;
esac
status="$(jq -er .erc_status "$report")" || exit 1
echo "klt erc exit=$rc erc_status=$status (4 clean without --pdk, 3 violations)"
[[ "$status" == "clean" ]]
