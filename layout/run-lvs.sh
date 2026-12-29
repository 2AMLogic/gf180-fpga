#!/usr/bin/env bash
# Gate-level LVS of the routed tile (T1 item 4, issue #24).
#
#   layout/run-lvs.sh           # regenerate layout/records/lvs.json
#   layout/run-lvs.sh --check   # klt lvs --check on the committed lvs report
#   layout/run-lvs.sh REQUEST REPORT  # paths relative to the caller's directory
#   layout/run-lvs.sh --check REPORT
#
# The default request is read on stdin from the repo root, so the repo-relative paths
# inside layout/records/lvs-request.json are the ones klt records and --check
# re-hashes. A single local compare (not a grid):
#   lvs.json          layout GDS vs the as-built netlist from the same
#                     place-and-route run (logic_tile_routed_routed.v). Item 4 cites this.
# lvs-vs-synth.json (layout GDS vs the pre-P&R synthesized netlist, #21;
# expected `mismatch`) is frozen evidence of why the synth netlist is not the
# reference: it is committed as recorded and is no longer re-run or --check'ed
# (issue #106).
# Needs the pinned PDK (flow/setup-pdk.sh) for the library pin order and deck.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(git -C "$here" rev-parse --show-toplevel)"
source "$root/flow/pdk-root.sh" || exit 2
pdk_init || exit 2
source "$root/flow/klt.sh" || exit 2
source "$root/flow/report-paths.sh" || exit 2

request=layout/records/lvs-request.json
report=layout/records/lvs.json
if [[ $# -le 1 ]]; then
  cd "$root" || exit 1
fi
if [[ "${1:-}" == "--check" ]]; then
  [[ $# -le 2 ]] || exit 2
  klt lvs --check "${2:-$report}"
  exit $?
elif [[ $# -eq 2 ]]; then
  request=$1
  report=$2
elif [[ $# -ne 0 ]]; then
  echo "usage: $0 [REQUEST REPORT | --check [REPORT]]" >&2
  exit 2
fi

klt lvs - --format json < "$request" > "$report"
rc=$?
echo "lvs: klt lvs exit=$rc (0 match, 3 mismatch)"
[[ $rc == 0 || $rc == 3 ]] || exit "$rc"
report_path_rewrite "$(pwd -P)" "$PDK_ROOT" -- "$report" || exit 1
klt env-provenance scan "$report"
