#!/usr/bin/env bash
# Regression net for verification/check_result.py (issue #312), the one
# verifier CI gates both bench tables on.
#
#   verification/test-check-result.sh
#
# The item-9 and fabric steps of .github/workflows/verification.yml used
# to carry the same inline assertions over the runner's result JSON; they
# now call check_result.py, which re-reads the serialized report
# independently of the runner's exit code (issue #35). This net keeps
# that verifier honest. Against a sound report in each suite's shape --
# item 9: several runs, a control on the first and on the last, excluded
# benches; fabric: one run, one control -- the verifier must accept the
# report and reject, by exit 1 naming the fault, every mutation the
# inline assertions used to catch:
#   overall fail; zero runs; a failed good leg under a passing overall;
#   no control at all; a control that passed; one not recorded as caught;
#   one expected to pass; one that failed to compile (on either control);
# plus a wrong, empty or missing Icarus version where a pin is expected,
# and a report that is absent, unreadable or not an object. The substring
# matters, not just the exit code: an exit-1-only check would pass with
# the wrong assertion doing the work. Two faults in one report must both
# be named.
#
# Hermetic: no PDK, no Icarus, no network. The reports are fixtures in
# the runner's own result shape; nothing outside the scratch tree is read
# or written.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
verifier="$root/verification/check_result.py"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }

# Sound reports in the shape verification/runner.py writes: the first
# control is the first run's, the second the last run's, so a verifier
# that looked only at runs[0] would miss a fault in the second.
cat > "$work/item9.json" <<'EOF'
{
  "table": "verification/item9/benches.json",
  "commit": "8232bb86deeb41fbc968eca979e8bc087b02a1e8",
  "tools": {"icarus": "13.0", "python": "3.12.3"},
  "runs": [
    {"id": "lut4_slice", "bench": "verification/common/tb_lut4_slice.v", "plusargs": [],
     "good": {"result": "pass", "verdict": "PASS: tb_lut4_slice -- 79 checks, 0 failures"},
     "negative_control": {"expected": "fail", "ok": true, "result": "fail",
                          "reason": "FAIL[1] lut4 truth table (combinational): expected=0 got=x (t=1000)"}},
    {"id": "logic_tile", "bench": "verification/common/tb_logic_tile.v", "plusargs": [],
     "good": {"result": "pass", "verdict": "PASS: tb_logic_tile -- 12 checks, 0 failures"}},
    {"id": "bitstream_top_reg", "bench": "verification/common/tb_logic_tile_bitstream.v", "plusargs": ["+mutate"],
     "good": {"result": "pass", "verdict": "PASS: tb_logic_tile_bitstream[reg] (139651 checks, 0 failures; 27/27 perturbations detected)"},
     "negative_control": {"expected": "fail", "ok": true, "result": "fail",
                          "reason": "FAIL: tb_logic_tile_bitstream[reg] (139651 checks, 3067 failures, 0 perturbations survived)"}}
  ],
  "excluded": [{"bench": "verification/common/tb_ctrl_route.v", "status": "not runnable: input missing",
                "reason": "needs +dir= and +list=; neither is in the stamp"}],
  "overall": "pass"
}
EOF
cat > "$work/fabric.json" <<'EOF'
{
  "table": "verification/fabric/benches.json",
  "commit": "8232bb86deeb41fbc968eca979e8bc087b02a1e8",
  "tools": {"icarus": "13.0", "python": "3.12.3"},
  "runs": [
    {"id": "fabric_2x2_bitstream", "bench": "verification/fabric/tb_fabric_2x2_bitstream.v", "plusargs": [],
     "good": {"result": "pass", "verdict": "PASS: fabric_2x2 bitstream assembly: 9 routes, 288 checks, 0 failures"},
     "negative_control": {"expected": "fail", "ok": true, "result": "fail",
                          "reason": "FAIL: ew got=d6000c04 exp=d5000c04 (t=1000)"}}
  ],
  "excluded": [],
  "overall": "pass"
}
EOF

# accept LABEL REPORT [VERIFIER ARGS...] -- [SUBSTRINGS OF THE SUMMARY LINE]
accept() {
  local label="$1" report="$2"
  shift 2
  local args=()
  while [[ "$1" != "--" ]]; do args+=("$1"); shift; done
  shift
  local out
  out="$(python3 -I "$verifier" "$report" ${args[@]+"${args[@]}"} 2>&1)" \
    || fail "[$label]: expected exit 0, got $?; output: $out"
  for want in "$@"; do
    grep -qF -- "$want" <<<"$out" \
      || fail "[$label]: output lacks '$want'; output: $out"
  done
  echo "ok [$label] accepted"
}

# reject LABEL REPORT [VERIFIER ARGS...] -- [SUBSTRINGS OF THE DIAGNOSTIC]
reject() {
  local label="$1" report="$2"
  shift 2
  local args=()
  while [[ "$1" != "--" ]]; do args+=("$1"); shift; done
  shift
  local out rc
  out="$(python3 -I "$verifier" "$report" ${args[@]+"${args[@]}"} 2>&1)" && rc=0 || rc=$?
  [[ "$rc" -eq 1 ]] \
    || fail "[$label]: expected exit 1, got $rc; output: $out"
  for want in "$@"; do
    grep -qF -- "$want" <<<"$out" \
      || fail "[$label]: output lacks '$want'; output: $out"
  done
  echo "ok [$label] rejected"
}

# The last run that carries a control (item 9: the third run; fabric: the only one)
last_nc() { jq '[range(.runs | length) as $i | select(.runs[$i].negative_control) | $i] | last' "$1"; }

for suite in item9 fabric; do
  base="$work/$suite.json"
  mut="$work/$suite.mutant.json"
  last="$(last_nc "$base")"
  first_id="$(jq -r '.runs[0].id' "$base")"   # the run the runs[0] cases perturb
  # one fact changed per case: every case starts from the sound report
  m() { jq "$1" "$base" > "$mut"; }

  case "$suite" in
    item9)  summary="3 bench run(s) passed, 2 negative control(s) failed as required, 1 excluded" ;;
    fabric) summary="1 bench run(s) passed, 1 negative control(s) failed as required, 0 excluded" ;;
  esac

  # the two CI invocations: item 9 with the pin, fabric without it
  accept "$suite sound report" "$base" -- "$summary"
  accept "$suite sound report under the matching pin" "$base" --icarus 13.0 -- "$summary"

  m '.overall = "fail"'
  reject "$suite overall fail" "$mut" -- "overall verdict is 'fail'"
  m '.runs = []'
  reject "$suite zero runs" "$mut" -- "no bench ran"
  m 'del(.runs)'
  reject "$suite no runs field" "$mut" -- "no bench ran"
  # a control-less run where there is one (item 9: the middle one), else the only run
  plain="$(jq '([range(.runs | length) as $i | select(.runs[$i].negative_control | not) | $i] | first) // 0' "$base")"
  plain_id="$(jq -r ".runs[$plain].id" "$base")"
  m ".runs[$plain].good.result = \"fail\""
  reject "$suite failed good leg under a passing overall" "$mut" -- "bench '$plain_id': good leg did not pass"
  m ".runs[$plain].good = {\"result\": \"fail\", \"reason\": \"no PASS: verdict line (bench ended without a verdict)\"}"
  reject "$suite bench that ended without a verdict" "$mut" -- "bench '$plain_id': good leg did not pass"
  m 'del(.runs[].negative_control)'
  reject "$suite no negative control" "$mut" -- "no negative control"
  m '.runs[0].negative_control.result = "pass"'
  reject "$suite control that passed" "$mut" -- "bench '$first_id': negative control did not fail"
  m ".runs[$last].negative_control.result = \"pass\""
  reject "$suite last run's control that passed" "$mut" -- "negative control did not fail"
  m '.runs[0].negative_control.ok = false'
  reject "$suite control not recorded as caught" "$mut" -- "bench '$first_id': negative control not recorded as caught"
  m '.runs[0].negative_control.expected = "pass"'
  reject "$suite control expected to pass" "$mut" -- "bench '$first_id': negative control expected 'pass'"
  m '.runs[0].negative_control.reason = "compile error"'
  reject "$suite control that failed to compile" "$mut" -- "bench '$first_id': negative control failed to compile"
  m ".runs[$last].negative_control.reason = \"compile error\""
  reject "$suite last run's control that failed to compile" "$mut" -- "negative control failed to compile"
  m '.runs[0].negative_control = null'
  reject "$suite control entry that is null" "$mut" -- "bench '$first_id': negative control expected None, not 'fail'"

  # every fault named, not only the first
  m '.overall = "fail" | .runs = []'
  reject "$suite two faults both named" "$mut" -- "overall verdict is 'fail'" "no bench ran"

  # the Icarus pin is checked only when one is given, and fail-closed
  reject "$suite wrong Icarus pin" "$base" --icarus 12.0 -- "Icarus '13.0' ran" "expected '12.0'"
  reject "$suite empty Icarus pin" "$base" --icarus "" -- "empty"
  m 'del(.tools.icarus)'
  reject "$suite report without an Icarus version under a pin" "$mut" --icarus 13.0 -- "no Icarus version" "expected '13.0'"
  accept "$suite report without an Icarus version, no pin asked" "$mut" -- "$summary"

  # a report that cannot be read is a failure, never a pass
  reject "$suite absent report" "$work/$suite.absent.json" -- "cannot read result JSON"
  printf '{"runs": [' > "$work/$suite.truncated.json"
  reject "$suite truncated report" "$work/$suite.truncated.json" -- "cannot read result JSON"
  printf '[]' > "$work/$suite.array.json"
  reject "$suite report that is not an object" "$work/$suite.array.json" -- "not an object"
done

echo "PASS: check_result.py accepts both sound reports and rejects every mutated one"
