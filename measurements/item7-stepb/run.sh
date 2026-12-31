#!/usr/bin/env bash
# Replay the Step B SDF-annotated benches (issue #400). Keep raw requests, klt
# output and logs in OUT/work. Exit 0: all timed cases pass. Exit 3: recorded
# kind of result, at least one timed case failed. Exit 2: replay error.
set -euo pipefail
if [[ $# != 1 ]]; then
  echo "usage: $0 NEW_OUTPUT_DIRECTORY" >&2
  exit 2
fi
out=$(realpath -m "$1")
repo="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
cd "$repo"
here=measurements/item7-stepb
# Exit 3 asserts agreement with this record, so do not simulate without it.
if [[ ! -f "$here/run.json" || ! -r "$here/run.json" ]]; then
  echo "item7-stepb: replay error: $here/run.json is missing or unreadable" >&2
  exit 2
fi
python3 -I "$here/replay.py" verify
source flow/pdk-root.sh || exit 2
pdk_init || exit 2
source flow/klt.sh
source flow/report-paths.sh
kbin=$(klt_bin_dir) || exit 2

rc=0
python3 -I "$here/replay.py" run "$kbin/klt" "$out" || rc=$?
if [[ $rc != 0 && $rc != 3 ]]; then
  exit 2
fi
# Publish repo-relative paths only, as the other measurement writers do.
report_path_rewrite "$repo" "$PDK_ROOT" "$out/work" -- \
  "$out"/reports/*.json "$out/run.json" "$out/annotation-check.json" || exit 2
python3 -I "$here/replay.py" compare "$here/run.json" "$out/run.json" || exit 2
exit "$rc"
