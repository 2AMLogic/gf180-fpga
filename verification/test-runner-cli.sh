#!/usr/bin/env bash
# CLI regression check for verification/runner.py (issue #211).
#
#   verification/test-runner-cli.sh
#
# Asserts one invariant:
#   A --vvp table that cannot yield a verdict -- no entries, or a `cases_from`
#   entry whose index holds no cases -- is rejected as a usage error (exit 2)
#   during table expansion, before any simulator runs or result file is
#   written, naming the table or index. Either one used to print OVERALL: PASS
#   and exit 0. That the committed table still expands and passes is CI's own
#   step (verification.yml "Stamped benches"), which needs the real simulator;
#   the table cases here run against the stub.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
runner="$root/verification/runner.py"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }

# A stub iverilog records every invocation, proving a rejected table fails
# before any simulation runs.
mkdir -p "$work/stub-bin"
cat > "$work/stub-bin/iverilog" <<EOF
#!/usr/bin/env bash
echo "iverilog invoked: \$*" >> "$work/sim-attempted"
exit 99
EOF
chmod +x "$work/stub-bin/iverilog"

# A --vvp table with no verdict to report is rejected like a usage error
# (issue #211): exit 2, a diagnostic naming the offending input, nothing
# simulated, no result file. The cases are scratch copies of the committed
# item-9 table with one fact changed each; `cases_from` resolves against the
# repo, so an absolute path is how a table reaches the scratch index.
expect_table_rejected() {
  local label="$1" table="$2"
  shift 2
  local result_json="$work/rejected.json"
  rm -f "$result_json" "$work/sim-attempted"
  local out rc
  out="$(PATH="$work/stub-bin:$PATH" python3 -I "$runner" --vvp "$table" --result "$result_json" 2>&1)" && rc=0 || rc=$?
  [[ "$rc" -eq 2 ]] \
    || fail "[$label]: expected exit 2, got $rc; output: $out"
  for want in "$@"; do
    grep -qF -- "$want" <<<"$out" \
      || fail "[$label]: output lacks '$want'; output: $out"
  done
  [[ ! -e "$work/sim-attempted" ]] \
    || fail "[$label]: simulator was invoked before the table was rejected ($(cat "$work/sim-attempted"))"
  [[ ! -e "$result_json" ]] \
    || fail "[$label]: result file was written despite the rejected table"
  echo "ok [$label] exit 2, rejected before simulation"
}

# no entries at all: the run that reported "0/0 bench runs passed" as a pass
jq '.runs = []' "$root/verification/item9/benches.json" > "$work/empty.json"
expect_table_rejected "empty runs array" "$work/empty.json" \
  "bench table $work/empty.json lists no runs"

# the other entries kept: only the corpus index redirected to a whitespace-only
# file, which silently dropped the 15 bitstream cases. The valid benches come
# first, so the stub staying untouched proves the table is rejected before any
# of them runs.
printf ' \n\t\n\n' > "$work/blank-index.txt"
jq --arg idx "$work/blank-index.txt" \
  '.runs |= map(if .cases_from then .cases_from = $idx else . end)' \
  "$root/verification/item9/benches.json" > "$work/blank-index.json"
expect_table_rejected "valid benches plus a whitespace-only corpus index" "$work/blank-index.json" \
  "bench table $work/blank-index.json" "index $work/blank-index.txt holds no cases"
