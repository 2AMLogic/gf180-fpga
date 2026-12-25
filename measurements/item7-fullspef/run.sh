#!/usr/bin/env bash
# Replay the archived fully annotated STA SDF (issue #351). Keep raw requests, klt output and logs in OUT/work.
set -euo pipefail
if [[ $# != 1 ]]; then
  echo "usage: $0 NEW_OUTPUT_DIRECTORY" >&2
  exit 2
fi
out=$(realpath -m "$1")
repo="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
cd "$repo"
source flow/pdk-root.sh || exit 2
pdk_init || exit 2
source flow/klt.sh
source flow/report-paths.sh
here=measurements/item7-fullspef
sha256sum --check "$here/inputs.sha256"
kbin=$(klt_bin_dir)
mkdir "$out"
mkdir "$out/work" "$out/reports"
sdf=$(jq -er '.corners[0].sdf.path | split("/") | last' "$here/sta.report.json")
gzip -dc "$here/$sdf.gz" > "$out/work/$sdf"

rc=0
python3 "$here/replay.py" "$kbin/klt" "$out" "$sdf" || rc=$?
if [[ $rc == 0 || $rc == 3 ]]; then
  # klt 0.9.2 echoes an absolute SDF path. Keep the raw report in work/ and
  # publish the same path rewrite used by the other measurement writers.
  shopt -s nullglob
  report_path_rewrite "$repo" "$PDK_ROOT" "$out/work" -- "$out"/reports/*.json "$out/run.json"
fi
exit "$rc"
