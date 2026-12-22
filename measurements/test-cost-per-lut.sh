#!/usr/bin/env bash
# Regression net for the cost-per-LUT4 generator's record/DEF agreement gate
# (PR #148 review, issue #143).
#
#   measurements/test-cost-per-lut.sh
#
# measurements/cost_per_lut.py derives the area per LUT4 twice -- from
# `die_area_um2` in layout/records/step0-par.json and, independently, from the
# DIEAREA outline of layout/logic_tile_routed.def -- and its report says the
# two give "the same" area at 0.1 um^2 and "the same" cost at five decimal
# places. Those two sentences used to be unconditional: with the record's
# die_area_um2 changed to 14000.0 beside the committed DEF, both modes exited
# 0 and the report called 3,342.192 um^2 "the same 3,500.0 um^2". A refreshed
# record beside a stale DEF would have published that cross-check.
#
# The generator now compares the two derivations at the precision each
# sentence prints and refuses to render when they differ. This script copies
# everything the generator reads into a scratch tree, asserts the committed
# inputs still reproduce the committed report byte for byte, then mismatches
# the inputs one way per case and requires, in write mode and in --check mode:
# a non-zero exit, a stderr diagnostic naming BOTH values, and a report that
# was neither rewritten nor created.
#
# The substrings matter, not just the exit code. Cases (c) and (d) each trip
# exactly one of the two comparisons and forbid the other's diagnostic, so
# neither comparison can pass with the other doing the work; --check on
# mismatched inputs exits non-zero for drift alone, so only the diagnostic
# shows the gate fired. Case (e) is the passing control: inputs that differ
# below both printed precisions must still render.
#
# Hermetic: no PDK, no klt, no network. The generator resolves ROOT from its
# own location, so a copied tree is a complete stand-in. Nothing outside the
# scratch tree is written; the checkout is byte-identical before and after.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT

committed="$root/measurements/cost-per-lut.md"
gen="$work/measurements/cost_per_lut.py"
report="$work/measurements/cost-per-lut.md"
record="$work/layout/records/step0-par.json"
def="$work/layout/logic_tile_routed.def"

area_diag="disagree on the area per LUT4 at the report's 0.1 um^2 precision"
cost_diag="disagree on the cost per LUT4 at five decimal places"

fail() { echo "FAIL: $*" >&2; exit 1; }

# (Re)copy every file the generator reads, pristine, so each case starts from
# the committed baseline and the cases are independent and order-insensitive.
stage_fixture() {
  rm -rf "$work/measurements" "$work/layout"
  mkdir -p "$work/measurements" "$work/layout/records"
  cp "$root/measurements/cost_per_lut.py" "$gen"
  cp "$committed" "$report"
  cp "$root/layout/records/step0-par.json" "$record"
  cp "$root/layout/logic_tile_routed.def" "$def"
}

# set_record_die_area <value>: rewrite only the record's top-level die_area_um2.
set_record_die_area() {
  python3 -I - "$record" "$1" <<'PY'
import json, sys
path, value = sys.argv[1], float(sys.argv[2])
with open(path, encoding="utf-8") as f:
    record = json.load(f)
record["die_area_um2"] = value
with open(path, "w", encoding="utf-8") as f:
    json.dump(record, f, indent=2)
    f.write("\n")
PY
}

# set_def_outline <x1> <y1>: rewrite only the DEF's DIEAREA upper-right corner
# (database units). Fails if the line was not there to rewrite, so a case
# cannot go vacuous on an unapplied perturbation.
set_def_outline() {
  sed -i "s/^DIEAREA ( 0 0 ) ( [0-9]* [0-9]* ) ;\$/DIEAREA ( 0 0 ) ( $1 $2 ) ;/" "$def"
  grep -qxF "DIEAREA ( 0 0 ) ( $1 $2 ) ;" "$def" \
    || fail "fixture: could not rewrite the DIEAREA line in a copy of layout/logic_tile_routed.def"
}

# generate [--check]: run the scratch generator; sets rc, out (stdout), err (stderr).
generate() {
  rc=0
  out="$(python3 -I "$gen" "$@" 2>"$work/stderr")" || rc=$?
  err="$(cat "$work/stderr")"
}

# assert_refused <label> <leg>: the last generate call must have exited
# non-zero, named every substring in want[] and none in forbid[].
assert_refused() {
  local label="$1" leg="$2" s
  [[ "$rc" -ne 0 ]] \
    || fail "[$label, $leg]: expected a non-zero exit, got 0 (stdout: $out)"
  for s in "${want[@]}"; do
    grep -qF -- "$s" <<<"$err" \
      || fail "[$label, $leg]: exited $rc but stderr lacks the required substring '$s'; observed stderr:
$err"
  done
  for s in "${forbid[@]}"; do
    if grep -qF -- "$s" <<<"$err"; then
      fail "[$label, $leg]: stderr carries the forbidden substring '$s'; observed stderr:
$err"
    fi
  done
}

# expect_refusal <label> <want>... [-- <forbid>...]
# The staged, already-perturbed inputs must be refused in all three legs:
# write mode (committed report left byte-identical), write mode with no
# report on disk (none created), and --check (no "up to date").
expect_refusal() {
  local label="$1"; shift
  want=(); forbid=()
  while [[ $# -gt 0 && "$1" != "--" ]]; do want+=("$1"); shift; done
  if [[ $# -gt 0 ]]; then shift; forbid=("$@"); fi
  want+=("measurements/cost-per-lut.md not rendered")

  generate
  assert_refused "$label" "write"
  cmp -s "$report" "$committed" \
    || fail "[$label, write]: the generator exited $rc but rewrote the report"

  rm "$report"
  generate
  assert_refused "$label" "write, no report on disk"
  [[ ! -e "$report" ]] \
    || fail "[$label, write, no report on disk]: the generator exited $rc but created the report"

  cp "$committed" "$report"
  generate --check
  assert_refused "$label" "--check"
  if grep -qF "is up to date" <<<"$out"; then
    fail "[$label, --check]: reported the committed report up to date on mismatched inputs"
  fi
  cmp -s "$report" "$committed" \
    || fail "[$label, --check]: --check modified the report"

  echo "ok [$label] refused in write, write-without-report and --check; matched: ${want[*]}"
}

# Baseline: the committed inputs must pass the gate and reproduce the
# committed report byte for byte, in both modes. Without it every refusal
# below would be meaningless.
stage_fixture
generate --check
[[ "$rc" -eq 0 ]] || fail "[baseline, --check]: expected exit 0, got $rc with: $err"
grep -qF "measurements/cost-per-lut.md is up to date" <<<"$out" \
  || fail "[baseline, --check]: exited 0 but did not report the report up to date"
rm "$report"
generate
[[ "$rc" -eq 0 ]] || fail "[baseline, write]: expected exit 0, got $rc with: $err"
cmp -s "$report" "$committed" \
  || fail "[baseline, write]: a fresh render of the committed inputs differs from the committed report"
echo "ok [baseline] committed inputs render the committed report byte for byte"

# (a) the reviewed reproduction: the record's die_area_um2 changed to 14000.0
# beside the committed DEF. 14000 / 4 = 3,500.0 um^2 against the DEF's
# 3,342.192; USD 0.00217 against USD 0.00207. Both comparisons fire.
stage_fixture
set_record_die_area 14000.0
expect_refusal "(a) record die_area_um2 = 14000.0, committed DEF" \
  "$area_diag" "the record gives 3,500.0 um^2" "the DEF outline gives 3,342.2 um^2" \
  "$cost_diag" "the record gives USD 0.00217" "the DEF outline gives USD 0.00207"

# (b) the other direction: a stale DEF beside the committed record. Outline
# 240,000 x 227,360 database units = 120.00 um x 113.68 um = 13,641.6 um^2,
# 3,410.4 um^2 per LUT4 and USD 0.00211, against the record's 3,342.2 and
# USD 0.00207.
stage_fixture
set_def_outline 240000 227360
expect_refusal "(b) DEF outline widened, committed record" \
  "$area_diag" "the record gives 3,342.2 um^2" "the DEF outline gives 3,410.4 um^2" \
  "$cost_diag" "the record gives USD 0.00207" "the DEF outline gives USD 0.00211"

# (c) the area comparison alone: 13380.0 / 4 = 3,345.0 um^2 is not the DEF's
# 3,342.2 um^2, yet both still cost USD 0.00207 at five decimals
# (0.00207121 against 0.00206947). The cost diagnostic must stay silent.
stage_fixture
set_record_die_area 13380.0
expect_refusal "(c) area differs at 0.1 um^2, cost agrees at five decimals" \
  "$area_diag" "the record gives 3,345.0 um^2" "the DEF outline gives 3,342.2 um^2" \
  -- "$cost_diag"

# (d) the cost comparison alone: the five-decimal rounding boundary USD
# 0.002075 sits at 3,351.125 um^2 per LUT4 (0.002075 x 12.92 mm^2 / USD 8).
# Record 13404.48 / 4 = 3,351.120 um^2 and DEF 235,200 x 227,968 database
# units = 13,404.5184 um^2 / 4 = 3,351.1296 um^2 both print as 3,351.1 um^2,
# but straddle that boundary: USD 0.00207 against USD 0.00208. The area
# diagnostic must stay silent.
stage_fixture
set_record_die_area 13404.48
set_def_outline 235200 227968
expect_refusal "(d) area agrees at 0.1 um^2, cost differs at five decimals" \
  "$cost_diag" "the record gives USD 0.00207" "the DEF outline gives USD 0.00208" \
  -- "$area_diag"

# (e) passing control: a record that differs from the DEF below both printed
# precisions (13368.7 / 4 = 3,342.175 um^2 against 3,342.192 um^2; both print
# 3,342.2 um^2 and USD 0.00207) is agreement as the report states it, and must
# render. The gate must not turn into "any difference fails".
stage_fixture
set_record_die_area 13368.7
generate
[[ "$rc" -eq 0 ]] \
  || fail "[(e) sub-precision difference]: expected the render to succeed, exited $rc with: $err"
grep -qF -- "-- the same 3,342.2 µm²" "$report" \
  || fail "[(e) sub-precision difference]: rendered, but the report lacks the area agreement sentence"
grep -qF "the same USD 0.00207 at five decimal places" <(tr '\n' ' ' < "$report") \
  || fail "[(e) sub-precision difference]: rendered, but the report lacks the cost agreement sentence"
generate --check
[[ "$rc" -eq 0 ]] \
  || fail "[(e) sub-precision difference]: --check after the render exited $rc with: $err"
echo "ok [(e) sub-precision difference renders] exit 0, both agreement sentences present"

echo "test-cost-per-lut: baseline + 4 mismatch cases x 3 legs + 1 passing control passed"
