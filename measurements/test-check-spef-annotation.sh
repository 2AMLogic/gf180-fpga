#!/usr/bin/env bash
# Regression net for the SPEF-annotation gate (issue #347).
#
#   measurements/test-check-spef-annotation.sh
#
# measurements/check_spef_annotation.py fails when any net of a routed design
# lacks parasitics, in a SPEF (static half: every DEF net has a *D_NET with a
# *CAP row, *PORTS equals the DEF's PINS) or in the klt sta report that read
# it (report half: every corner fully annotated, no discarded record, bound
# to the DEF's sha256). This script runs it over the committed records and
# over doctored copies of them, and requires the exit status, the names it
# prints and --json to agree.
#
# Hermetic: no PDK, no klt, no OpenROAD, no network. Every doctored input is
# written under a scratch tree; the checkout is byte-identical before and
# after. Run from anywhere.
#
# Cases, in order:
#   (a) positive control: the item5-24um-fullspef pair passes, 369 nets
#   (b) one *D_NET block removed from the SPEF: fails naming that net only
#   (c) one *D_NET block's *CAP rows removed: fails naming that net only
#   (d) a report doctored to 368/369 at one corner, with a partially
#       unannotated driver at another: fails naming the net, the driver and
#       each corner, and no other
#   (e) the committed partial record (item5-24um): fails, naming the 36
#       slice nets, the 176 promoted ports and the per-corner counts
#   (f) the complete SPEF with the report that read the PARTIAL one: the
#       static half passes, the report half fails at all 15 corners -- so
#       neither half can be dropped
#   (g) a report bound to another DEF: fails on the hash
#   (h) a missing input: exit 2
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
export LC_ALL=C

check="$root/measurements/check_spef_annotation.py"
def="$root/layout/logic_tile_routed.def"
full="$root/measurements/item5-24um-fullspef"
partial="$root/measurements/item5-24um"
before="$(git -C "$root" status --porcelain --untracked-files=all | sha256sum)"

run_check() {  # run_check OUT ERR -- args... ; returns the check's exit status
  local out="$1" err="$2"; shift 2
  python3 -I "$check" --def "$def" "$@" > "$out" 2> "$err" || return $?
  return 0
}
expect_pass() {  # expect_pass LABEL OUT ERR
  grep -q '^check-spef-annotation: ok: all 369 DEF nets carry parasitics' "$2" \
    || { echo "negative control $1: expected the ok line, got: $(cat "$2" "$3")"; exit 1; }
  [[ ! -s "$3" ]] || { echo "negative control $1: unexpected stderr: $(cat "$3")"; exit 1; }
  echo "  $1: pass"
}
expect_fail() {  # expect_fail LABEL ERR SUMMARY_SUBSTRING NEEDLE... ; needles must all appear on stderr
  local label="$1" err="$2" summary="$3"; shift 3
  grep -qF "$summary" "$err" || { echo "negative control $label: stderr lacks '$summary': $(cat "$err")"; exit 1; }
  local needle
  for needle in "$@"; do
    grep -qF -- "$needle" "$err" || { echo "negative control $label: stderr does not name '$needle'"; exit 1; }
  done
  echo "  $label: fails as expected ($summary)"
}
expect_absent() {  # expect_absent LABEL ERR SUBSTRING
  grep -qF -- "$3" "$2" && { echo "negative control $1: stderr should not contain '$3': $(cat "$2")"; exit 1; }
  return 0
}
expect_exit() {  # expect_exit STATUS LABEL CMD... : fail unless CMD exits with STATUS
  local want="$1" label="$2" rc=0; shift 2
  "$@" || rc=$?
  [[ "$rc" -eq "$want" ]] || { echo "$label: expected exit $want, got $rc"; exit 1; }
}

echo "(a) positive control: the fully annotated record"
run_check "$work/a.out" "$work/a.err" --spef "$full/logic_tile_routed.spef" \
  --report "$full/sta-spef.report.json" --json "$work/a.json"
expect_pass "full record" "$work/a.out" "$work/a.err"
jq -e '.passed == true and (.static.nets_missing_dnet | length) == 0 and (.static.spef_ports == 193)
       and (.reports | length) == 1 and (.reports[0].corners | length) == 15' "$work/a.json" >/dev/null \
  || { echo "(a) --json verdict is not a pass with 193 ports and 15 corners"; exit 1; }

echo "(b) one *D_NET block removed"
python3 - "$full/logic_tile_routed.spef" "$work/removed.spef" <<'PY'
import sys
src, dst = sys.argv[1:3]
drop = r"*D_NET g_slice\[2\]\.u_slice/_05_ "
out, skipping = [], False
for line in open(src):
    if line.startswith(drop):
        skipping = True
    elif skipping and line.startswith("*END"):
        skipping = False
        continue
    if not skipping:
        out.append(line)
assert sum(1 for l in out if l.startswith("*D_NET")) == 368
open(dst, "w").writelines(out)
PY
expect_exit 1 "(b)" run_check "$work/b.out" "$work/b.err" --spef "$work/removed.spef"
expect_fail "removed *D_NET" "$work/b.err" "1 static and 0 report failure(s)" \
  "1 of 369 DEF nets have no *D_NET block" "g_slice[2].u_slice/_05_"
expect_absent "removed *D_NET" "$work/b.err" "g_slice[2].u_slice/_04_"

echo "(c) one *D_NET block's *CAP rows removed"
python3 - "$full/logic_tile_routed.spef" "$work/emptied.spef" <<'PY'
import sys
src, dst = sys.argv[1:3]
target = r"*D_NET g_slice\[1\]\.u_slice/ff_q "
out, in_target, in_cap = [], False, False
for line in open(src):
    if line.startswith(target):
        in_target = True
    elif line.startswith("*D_NET") or line.startswith("*END"):
        in_target, in_cap = False, False
    elif in_target and line.startswith("*CAP"):
        in_cap = True
    elif in_target and line.startswith("*RES"):
        in_cap = False
    if in_target and in_cap and line.strip():
        continue
    out.append(line)
assert sum(1 for l in out if l.startswith("*D_NET")) == 369
open(dst, "w").writelines(out)
PY
expect_exit 1 "(c)" run_check "$work/c.out" "$work/c.err" --spef "$work/emptied.spef"
expect_fail "emptied *CAP" "$work/c.err" "1 static and 0 report failure(s)" \
  "1 DEF net(s) have a *D_NET block with no *CAP row" "g_slice[1].u_slice/ff_q"
expect_absent "emptied *CAP" "$work/c.err" "g_slice[0].u_slice/_00_"

echo "(d) a report doctored at two corners"
jq '.corners[7].spef_annotation.nets_annotated = 368
    | .corners[7].spef_annotation.design_nets_annotated = 368
    | .corners[7].spef_annotation.design_nets_missing_sample = ["g_slice[2].u_slice/_05_"]
    | .corners[7].spef_annotation.annotation_complete = false
    | .corners[2].spef_annotation.partially_unannotated_driver_count = 1
    | .corners[2].spef_annotation.partially_unannotated_driver_sample = ["clkbuf_0_clk/Z"]' \
  "$full/sta-spef.report.json" > "$work/doctored.json"
jq -e '.corners[7].corner == "ss_125C_3v00" and .corners[2].corner == "ff_125C_5v50"' "$work/doctored.json" >/dev/null
expect_exit 1 "(d)" run_check "$work/d.out" "$work/d.err" --json "$work/d.json" \
  --spef "$full/logic_tile_routed.spef" --report "$work/doctored.json"
expect_fail "doctored report" "$work/d.err" "0 static and 2 report failure(s)" \
  "[ss_125C_3v00]: 368 of 369 nets annotated" "g_slice[2].u_slice/_05_" \
  "[ff_125C_5v50]: 1 partially unannotated driver(s): clkbuf_0_clk/Z"
expect_absent "doctored report" "$work/d.err" "all 15 corners"
jq -e '.passed == false and (.static_failures | length) == 0 and (.reports[0].failures | length) == 2' \
  "$work/d.json" >/dev/null || { echo "(d) --json verdict is wrong"; exit 1; }

echo "(e) the committed partial record must fail"
expect_exit 1 "(e)" run_check "$work/e.out" "$work/e.err" --json "$work/e.json" \
  --spef "$partial/logic_tile_routed.spef" --report "$partial/sta-spef.report.json"
expect_fail "item5-24um record" "$work/e.err" "2 static and 60 report failure(s)" \
  "36 of 369 DEF nets have no *D_NET block" "g_slice[0].u_slice/_00_" "g_slice[1].u_slice/ff_q" "+16 more" \
  "176 of 369 *PORTS entries" "an extract run without --def-pins" \
  "[all 15 corners]: 333 of 369 nets annotated" "[all 15 corners]: 36 unannotated driver(s)" \
  "[all 15 corners]: 140 partially unannotated driver(s)" "[all 15 corners]: 1037 read_spef reader warning(s)"
expect_absent "item5-24um record" "$work/e.err" "g_slice[0]_u_slice/_00_"
jq -e '.passed == false and (.static.nets_missing_dnet | length) == 36
       and (.static.ports_not_def_pins | length) == 176
       and (.reports[0].failures | length) == 60' "$work/e.json" >/dev/null \
  || { echo "(e) --json verdict is wrong"; exit 1; }

echo "(f) complete SPEF, report that read the partial one"
expect_exit 1 "(f)" run_check "$work/f.out" "$work/f.err" \
  --spef "$full/logic_tile_routed.spef" --report "$full/sta-control-spef.report.json"
expect_fail "mixed pair" "$work/f.err" "0 static and 60 report failure(s)" \
  "[all 15 corners]: 333 of 369 nets annotated"
expect_absent "mixed pair" "$work/f.err" "DEF nets have no *D_NET"

echo "(g) a report bound to another DEF"
sed 's/^DIEAREA.*$/DIEAREA ( 0 0 ) ( 100 100 ) ; /' "$def" > "$work/other.def"
cmp -s "$def" "$work/other.def" && { echo "(g) the DEF copy did not change"; exit 1; }
expect_exit 1 "(g)" python3 -I "$check" --def "$work/other.def" --spef "$full/logic_tile_routed.spef" \
  --report "$full/sta-spef.report.json" > "$work/g.out" 2> "$work/g.err"
expect_fail "wrong DEF" "$work/g.err" "0 static and 1 report failure(s)" \
  "provenance.input.content_hash"
expect_absent "wrong DEF" "$work/g.err" "nets annotated"

echo "(h) a missing input"
expect_exit 2 "(h)" python3 -I "$check" --def "$def" --spef "$work/absent.spef" > "$work/h.out" 2> "$work/h.err"
grep -q '^check-spef-annotation: error:' "$work/h.err" || { echo "(h) no error line"; exit 1; }
echo "  missing input: exit 2"

after="$(git -C "$root" status --porcelain --untracked-files=all | sha256sum)"
[[ "$before" == "$after" ]] || { echo "the checkout changed during the test"; exit 1; }
[[ ! -e "$work/a.json" || -s "$work/a.json" ]] || { echo "--json wrote nothing"; exit 1; }
echo "check-spef-annotation: all 8 cases behave as required; checkout unchanged"
