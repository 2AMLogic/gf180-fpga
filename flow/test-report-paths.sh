#!/usr/bin/env bash
# PDK-free test of the record path rewrite the smoke, tile synthesis,
# place-and-route and LVS record writers share, flow/report-paths.sh (issues
# #205 and #208).
#
#   flow/test-report-paths.sh
#
# The rewrite is what turns a klt JSON report into committed evidence: a
# symbolic $PDK_ROOT, no per-run scratch prefix, repo-relative paths otherwise.
# It has to recognise the PDK root before the checkout prefix, because the
# default install target is inside the checkout (flow/.pdk-root): stripped
# checkout-first, a checkout-local layer map loses the head of its path and
# the record says flow/.pdk-root/... where an external PDK says $PDK_ROOT/....
#
# Nothing is downloaded and no PDK, klt or yosys is needed. Sections 1-6 run
# the rewrite as a text filter over fixture roots. Sections 7-8 read the
# committed records as fixtures and never write them. Section 9 checks that the
# four writers delegate. Section 10 copies flow/tile/run-synth.sh into a
# scratch checkout and runs the copy against a fixture PDK store and a stub
# klt, which is how the writer's own call -- its scratch argument, its
# redirections, its netlist selection and its provenance scan -- is exercised
# without the HDL tools.
# Section 11 runs the smoke writer with both klt deck representations.
# Section 12 runs the item 5 timing replay's control and anatomy phases with a
# stub STA report, and checks what each stages from measurements/item5-24um.
# Section 13 runs the replay's summary phase with no PDK, and checks that it
# only reads the tree it is given.
# Section 14 checks that the ERC writer fails if it cannot replace its report.
#
# SC2016 is deliberate: the expected records carry a literal $PDK_ROOT, which
# only single quotes preserve.
# shellcheck disable=SC2016
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }

# These prefixes appear only in report text. The writer test below uses real
# temporary directories.
checkout=/checkout
local_pdk="$checkout/flow/.pdk-root"
external_pdk=/external-pdk
scratch=/scratch
layer_map="gf180mcuD/libs.tech/klayout/tech/gf180mcu.map"

# report <pdk_root> -> the issue's sample: a layer-map path and a request path
report() {
  cat <<EOF
{
  "layer_map": {
    "path": "$1/$layer_map"
  },
  "request": {
    "path": "$checkout/layout/par.json",
    "scope": "repo"
  }
}
EOF
}

want='{
  "layer_map": {
    "path": "$PDK_ROOT/gf180mcuD/libs.tech/klayout/tech/gf180mcu.map"
  },
  "request": {
    "path": "layout/par.json",
    "scope": "repo"
  }
}'

# synth_report <pdk_root> <scratch> -> what a klt run from a scratch tree laid
# out like the checkout leaves behind: scratch-absolute paths and a PDK path
synth_report() {
  cat <<EOF
{
  "netlist_path": {
    "path": "$2/flow/tile/.klt/synthesize/run-0/logic_tile_routed_synth.v",
    "scope": "repo"
  },
  "rtl": {
    "path": "$2/rtl/common/logic_tile.v"
  },
  "request": {
    "path": "$2/flow/tile/synth.json"
  },
  "layer_map": {
    "path": "$1/$layer_map"
  }
}
EOF
}

synth_want='{
  "netlist_path": {
    "path": "flow/tile/.klt/synthesize/run-0/logic_tile_routed_synth.v",
    "scope": "repo"
  },
  "rtl": {
    "path": "rtl/common/logic_tile.v"
  },
  "request": {
    "path": "flow/tile/synth.json"
  },
  "layer_map": {
    "path": "$PDK_ROOT/gf180mcuD/libs.tech/klayout/tech/gf180mcu.map"
  }
}'

# shellcheck disable=SC1091  # the file under test is located at run time
source "$root/flow/report-paths.sh"

expect_unchanged() {
  local input="$1"
  shift
  report_path_rewrite "$@" < "$input" > "$work/normalized" && cmp "$input" "$work/normalized"
}

# ---------------------------------------------------------------- 1. a PDK inside the checkout
out="$(report_path_rewrite "$checkout" "$local_pdk" <<<"$(report "$local_pdk")")"
[[ "$out" == "$want" ]] || fail "checkout-local PDK: record is not the reference form: $out"

# Only the PDK directory itself and its children take the symbolic prefix.
out="$(report_path_rewrite "$checkout" "$local_pdk" -- <<EOF
["$local_pdk", "$local_pdk/map", "$local_pdk-backup/map", "$checkout/flow/Xpdk-root/map"]
EOF
)"
[[ "$out" == '["$PDK_ROOT", "$PDK_ROOT/map", "flow/.pdk-root-backup/map", "flow/Xpdk-root/map"]' ]] \
  || fail "PDK directory boundary: $out"

# ---------------------------------------------------------------- 2. an external PDK
out="$(report_path_rewrite "$checkout" "$external_pdk" <<<"$(report "$external_pdk")")"
[[ "$out" == "$want" ]] || fail "external PDK: record is not the reference form: $out"

# ---------------------------------------------------------------- 3. negative control
# The expressions the three writers carried before #205, checkout prefix
# first, on the same input: they must still show the defect, or sections 1-2
# would pass for the wrong reason.
out="$(report "$local_pdk" | sed -e "s#$checkout/##g" -e "s#$local_pdk#\$PDK_ROOT#g")"
[[ "$out" == *'"path": "flow/.pdk-root/gf180mcuD/'* ]] \
  || fail "negative control: the checkout-first order no longer shows the defect: $out"

# ---------------------------------------------------------------- 4. the synthesis writer's scratch prefix
for pdk in "$local_pdk" "$external_pdk"; do
  out="$(report_path_rewrite "$checkout" "$pdk" "$scratch" <<<"$(synth_report "$pdk" "$scratch")")"
  [[ "$out" == "$synth_want" ]] || fail "scratch prefix (pdk=$pdk): record is not the reference form: $out"
done

# The scratch prefix is stripped only where a scratch directory is passed:
# the smoke and P&R writers pass none, so a scratch path must survive them.
in="$(synth_report "$external_pdk" "$scratch")"
out="$(report_path_rewrite "$checkout" "$external_pdk" <<<"$in")"
[[ "$out" == "$(synth_report '$PDK_ROOT' "$scratch")" ]] \
  || fail "a scratch path was stripped without a <scratch> argument: $out"

# A scratch directory under the checkout loses its own prefix first.
nested="$checkout/tmp/run-0"
out="$(report_path_rewrite "$checkout" "$local_pdk" "$nested" <<<"$(synth_report "$local_pdk" "$nested")")"
[[ "$out" == "$synth_want" ]] || fail "scratch inside the checkout: record is not the reference form: $out"

# The checkout and scratch arguments are literal directories, too.
out="$(report_path_rewrite '/repo.v1' '/pdk[0]#1' '/scratch.v1' <<'EOF'
["/repo.v1/a", "/repoXv1/a", "/other/repo.v1/a", "/scratch.v1/b", "/scratchXv1/b", "/pdk[0]#1/map", "/pdk0#1/map"]
EOF
)"
[[ "$out" == '["a", "/repoXv1/a", "/other/repo.v1/a", "b", "/scratchXv1/b", "$PDK_ROOT/map", "/pdk0#1/map"]' ]] \
  || fail "literal directory names: $out"

# ---------------------------------------------------------------- 5. deck paths and in-place rewrites
# Exercise both key orders and compare nested decks against the external
# representation, including klt's spelling of 1e+39.
deck_report() {
  python3 -I -m json.tool --indent 2 <<EOF
{
  "provenance": {"deck": {"name": "tt", "content_hash": "sha256:abc", "released": false, "path": $1}},
  "corners": [
    {"deck": {"path": $2}},
    {"deck": {"path": {"scope": "repo", "path": "layout/custom.lib"}}},
    {"deck": {"path": {"scope": "repo", "path": "flow/.pdk-root-backup/a.lib"}}},
    {"deck": {"path": {"scope": "repo", "path": "flow/Xpdk-root/a.lib"}}},
    {"deck": {"path": {"scope": "external", "path": "flow/.pdk-root/a.lib"}}},
    {"deck": {"path": {"path": null, "scope": "external"}}},
    {"deck": {"name": "ss"}},
    {"deck": "gf180mcu"}
  ],
  "netlist": {"scope": "repo", "path": "flow/.pdk-root/netlist.v"},
  "engine_logs": ["flow/.pdk-root/log"],
  "slack": 1e+39
}
EOF
}
external_path='{"path":null,"scope":"external"}'
deck_report '{"path":"flow/.pdk-root/tt.lib","scope":"repo"}' \
            '{"scope":"repo","path":"flow/.pdk-root"}' > "$work/local.json"
deck_report "$external_path" "$external_path" > "$work/external.json"
report_path_rewrite "$checkout/" "$local_pdk/" < "$work/local.json" | cmp - "$work/external.json" \
  || fail "checkout-local deck paths differ from the external record"
report_path_rewrite "$checkout" "$checkout/my \"pdk\"" \
  <<< '{"deck":{"path":{"scope":"repo","path":"my \"pdk\"/tt.lib"}}}' \
  | jq -e '.deck.path == {"path":null,"scope":"external"}' > /dev/null \
  || fail "missed a checkout-local PDK with JSON escapes in its name"
for pdk in "$external_pdk" "$checkout-other/flow/.pdk-root" "$checkout/"; do
  expect_unchanged "$work/local.json" "$checkout" "$pdk" \
    || fail "normalized a deck without a checkout-local PDK (pdk=$pdk)"
done
# Preserve original bytes (including whitespace) when there is no match.
for sample in '{"deck": { "name": "flow/.pdk-root" }}' 'partial {"deck":"flow/.pdk-root"'; do
  printf %s "$sample" > "$work/sample"
  expect_unchanged "$work/sample" "$checkout" "$local_pdk" \
    || fail "reformatted an unchanged report"
done

mkdir -p "$work/rec"
cp "$work/local.json" "$work/rec/a.json"
report "$local_pdk" > "$work/rec/b.json"
out="$(report_path_rewrite "$checkout" "$local_pdk" -- "$work"/rec/*.json)"
[[ -z "$out" ]] || fail "in place: wrote to stdout as well: $out"
cmp "$work/rec/a.json" "$work/external.json" || fail "in place: deck paths differ"
[[ "$(cat "$work/rec/b.json")" == "$want" ]] || fail "in place: layer map differs"
if report_path_rewrite "$checkout" "$local_pdk" -- "$work/rec/missing" 2>"$work/stderr"; then
  fail "in place: accepted a missing input"
fi
[[ "$(ls -A "$work/rec")" == $'a.json\nb.json' ]] || fail "in place: left a file behind"

printf '["%s/build--/layout/par.json", "--/file"]\n' "$checkout" > "$work/no-scratch.json"
report_path_rewrite "$checkout" "$local_pdk" -- "$work/no-scratch.json"
jq -e '. == ["build--/layout/par.json", "--/file"]' "$work/no-scratch.json" > /dev/null \
  || fail "no scratch argument: --/ in a directory name was stripped"

# ---------------------------------------------------------------- 6. a refused call rewrites nothing
# An empty <pdk_root> would otherwise become an empty pattern, which prefixes
# every line of the record with $PDK_ROOT.
report "$local_pdk" > "$work/guard.json"
out="$(report_path_rewrite "" "$local_pdk" < "$work/guard.json" 2>"$work/stderr")" \
  && fail "an empty <repo> was accepted"
[[ -z "$out" ]] || fail "an empty <repo> rewrote the input"
grep -q 'report_path_rewrite: <repo> and <pdk_root> are required' "$work/stderr" \
  || fail "an empty <repo>: no diagnostic: $(cat "$work/stderr")"
out="$(report_path_rewrite "$checkout" "" < "$work/guard.json" 2>"$work/stderr")" \
  && fail "an empty <pdk_root> was accepted"
[[ -z "$out" ]] || fail "an empty <pdk_root> rewrote the input"
grep -q 'report_path_rewrite: <repo> and <pdk_root> are required' "$work/stderr" \
  || fail "an empty <pdk_root>: no diagnostic: $(cat "$work/stderr")"

# Files must follow --; without it the first would be read as <scratch>.
cp "$work/rec/b.json" "$work/rec/c.json"
cp "$work/rec/b.json" "$work/rec/d.json"
report_path_rewrite "$checkout" "$local_pdk" "$work/rec/c.json" "$work/rec/d.json" 2>"$work/stderr" \
  && fail "files without -- were accepted"
grep -q 'report_path_rewrite: expected -- before' "$work/stderr" \
  || fail "files without --: no diagnostic: $(cat "$work/stderr")"
cmp -s "$work/rec/c.json" "$work/rec/d.json" || fail "files without --: a file was rewritten"
rm "$work/rec/c.json" "$work/rec/d.json"

# ---------------------------------------------------------------- 7. committed evidence is left alone
# Every committed record is already in final form, so the rewrite its own
# writer applies must return it unchanged from either PDK location.
for pdk in "$local_pdk" "$external_pdk"; do
  for rec in "$root/layout/records/lvs.json" "$root/layout/records/step0-par.json" \
      "$root"/flow/smoke/records/mcu*.json \
      "$root"/measurements/item5-timing-iteration/reports/*/*.json; do
    expect_unchanged "$rec" "$checkout" "$pdk" \
      || fail "$rec is changed by the rewrite (pdk=$pdk)"
  done
  rec="$root/flow/tile/records/synth.json"
  expect_unchanged "$rec" "$checkout" "$pdk" "$scratch" \
    || fail "$rec is changed by the rewrite (pdk=$pdk)"
done

# A ciel store's resolved version directory folds back onto the variant path.
rev=f6eeac7dad085ffcc829ccfd721f7b4ce39edcf7
got="$(printf '{"path": "%s/ciel/gf180mcu/versions/%s/gf180mcuD/x.spice"}\n' "$external_pdk" "$rev" \
  | report_path_rewrite "$checkout" "$external_pdk")"
[[ "$got" == '{"path": "$PDK_ROOT/gf180mcuD/x.spice"}' ]] \
  || fail "a resolved ciel version directory was not folded onto \$PDK_ROOT: $got"

# ---------------------------------------------------------------- 8. committed evidence round-trips
# Put back what the P&R and LVS writers stripped -- the checkout prefix on
# every repo-relative path, and a real PDK root in place of $PDK_ROOT -- and
# the rewrite must reproduce the committed record byte for byte from either
# PDK location: the issue's check, on the real records.
for pdk in "$local_pdk" "$external_pdk"; do
  record="$root/layout/records/step0-par.json"
  sed -E -e "s#\"(layout|flow)/#\"$checkout/\\1/#g" -e "s#\\\$PDK_ROOT#$pdk#g" \
    "$record" > "$work/raw-par.json"
  if [[ "$pdk" == "$local_pdk" ]]; then
    jq --arg dir "flow/.pdk-root/gf180mcuD/libs.ref/gf180mcu_fd_sc_mcu7t5v0/lib" \
      '.provenance.deck |= (.path = {path: ($dir + "/" + .name + ".lib"), scope: "repo"})' \
      "$work/raw-par.json" > "$work/raw-local.json"
    mv "$work/raw-local.json" "$work/raw-par.json"
  fi
  jq -e --arg checkout "$checkout" --arg map "$pdk/$layer_map" \
    '.netlist.path == ($checkout + "/flow/tile/netlist/logic_tile_routed_synth.v") and .layer_map.path == $map' \
    "$work/raw-par.json" > /dev/null || fail "round trip: netlist or layer map was not expanded (pdk=$pdk)"
  report_path_rewrite "$checkout" "$pdk" < "$work/raw-par.json" | cmp -s - "$record" \
    || fail "round trip: the P&R record did not come back byte for byte (pdk=$pdk)"

  record="$root/layout/records/lvs.json"
  sed -E -e "s#\"(layout|flow)/#\"$checkout/\\1/#g" -e "s#\\\$PDK_ROOT#$pdk#g" \
    "$record" > "$work/raw-lvs.json"
  jq -e --arg checkout "$checkout" \
    --arg spice "$pdk/gf180mcuD/libs.ref/gf180mcu_fd_sc_mcu7t5v0/spice/gf180mcu_fd_sc_mcu7t5v0.spice" \
    '.layout.path == ($checkout + "/layout/logic_tile_routed.gds") and .provenance.pin_order_sources[0].path == $spice' \
    "$work/raw-lvs.json" > /dev/null || fail "round trip: layout or pin-order source was not expanded (pdk=$pdk)"
  report_path_rewrite "$checkout" "$pdk" < "$work/raw-lvs.json" | cmp -s - "$record" \
    || fail "round trip: the LVS record did not come back byte for byte (pdk=$pdk)"
done

# ---------------------------------------------------------------- 9. the four writers delegate
for w in flow/smoke/run-smoke.sh flow/tile/run-synth.sh layout/run-par.sh layout/run-lvs.sh; do
  grep -q 'report-paths\.sh' "$root/$w" || fail "$w does not source flow/report-paths.sh"
  grep -q 'report_path_rewrite ' "$root/$w" || fail "$w does not call report_path_rewrite"
  grep -q 'PDK_ROOT#g' "$root/$w" && fail "$w carries its own \$PDK_ROOT substitution again"
done

# ---------------------------------------------------------------- 10. the synthesis writer, end to end
# run-synth.sh derives everything from its own location, so the copy is the
# one exercised, through a symlink to the checkout. pdk_init verifies only
# <root>/<variant>/SOURCES and the library directories (flow/test-pdk-root.sh),
# so a store of nearly empty directories stands in for the 3.6 GB one.
mkdir -p "$work/e2e"
tree="$work/linked-checkout"
ln -s "$work/e2e" "$tree"
external_pdk="$work/pdk.v1"
mkdir -p "$tree/flow/tile" "$tree/rtl" "$work/home"
cp "$root/flow/report-paths.sh" "$root/flow/pdk-root.sh" "$root/flow/pdk.json" "$tree/flow/"
cp "$root/flow/tile/run-synth.sh" "$root/flow/tile/synth.json" "$tree/flow/tile/"
git init -q "$tree"

rev="$(jq -er .open_pdks_revision "$tree/flow/pdk.json")"
mapfile -t variants < <(jq -er '.variants[]' "$tree/flow/pdk.json")
mapfile -t libs < <(jq -er '.libraries[]' "$tree/flow/pdk.json")

# mkstore <root>
mkstore() {
  local v l
  for v in "${variants[@]}"; do
    mkdir -p "$1/$v"
    printf 'open_pdks %s\n' "$rev" > "$1/$v/SOURCES"
    for l in "${libs[@]}"; do mkdir -p "$1/$v/libs.ref/$l"; done
  done
}
mkstore "$tree/flow/.pdk-root"
mkstore "$external_pdk"

# klt stub. `synthesize` writes the netlist klt would and prints a report
# carrying the host-absolute paths klt would record: inside the scratch run
# dir ($PWD, the request), in the checkout itself (the rtl symlink,
# resolved), and under $PDK_ROOT. The netlist path is the one klt reports:
# repo-relative to the Git root of the scratch tree it ran in. The
# environment decides what the run leaves behind (REPORTED_NETLIST and
# DECOY_NETLIST carry the two netlists' contents):
#   KLT_NETLIST   reported  a netlist the report names (default)
#                 none      a report without netlist_path
#                 dangling  a report naming a netlist the run did not write
#   KLT_DECOY     non-empty: a second netlist the report does not name, in
#                 another run dir and newer than the reported one
# `env-provenance scan` logs its call and fails should any of those three
# prefixes have survived in the record.
cat > "$tree/flow/klt.sh" <<'EOF'
klt() {
  case "$1" in
    synthesize)
      netlist=.klt/synthesize/run-0/logic_tile_routed_synth.v
      netlist_path=null
      if [[ "${KLT_NETLIST:-reported}" != none ]]; then
        mkdir -p "${netlist%/*}"
        printf '%s\n' "$REPORTED_NETLIST" > "$netlist"
        touch -t 202001010000 "$netlist"
        netlist_path="{
    \"path\": \"$netlist\",
    \"scope\": \"repo\"
  }"
        [[ "${KLT_NETLIST:-reported}" != dangling ]] || rm "$netlist"
        [[ "${KLT_NETLIST:-reported}" != unreadable ]] || chmod 000 "$netlist"
        case "${KLT_NETLIST:-reported}" in
          outside|outside-link|absolute)
            # a real, readable file beside the run root's parent
            printf '%s\n' "$REPORTED_NETLIST" > ../outside.v
            case "$KLT_NETLIST" in
              outside) netlist=../outside.v ;;
              outside-link) ln -s ../outside.v .klt/link.v; netlist=.klt/link.v ;;
              absolute) netlist="$(cd .. && pwd)/outside.v" ;;
            esac
            netlist_path="{
    \"path\": \"$netlist\",
    \"scope\": \"repo\"
  }" ;;
        esac
      fi
      if [[ -n "${KLT_DECOY:-}" ]]; then
        mkdir -p .klt/synthesize/run-decoy
        printf '%s\n' "$DECOY_NETLIST" > .klt/synthesize/run-decoy/logic_tile_routed_synth.v
        touch -t 202101010000 .klt/synthesize/run-decoy/logic_tile_routed_synth.v
      fi
      rtl="$(cd ../../rtl && pwd -P)"
      physical_pdk="$(cd "$PDK_ROOT" && pwd -P)"
      library=gf180mcuD/libs.ref/gf180mcu_fd_sc_mcu7t5v0/lib/tt.lib
      deck_path=null
      deck_scope=external
      if [[ "$physical_pdk" == "$REPO_ROOT/"* ]]; then
        deck_path="\"${physical_pdk#"$REPO_ROOT/"}/$library\""
        deck_scope=repo
      fi
      printf '%s\n' "$(cd ../.. && pwd)" > "$KLT_SCRATCH_LOG"
      cat <<JSON
{
  "netlist_path": $netlist_path,
  "rtl": {
    "path": "$rtl/common/logic_tile.v",
    "scope": "external"
  },
  "request": {
    "path": "$PWD/synth.json"
  },
  "layer_map": {
    "path": "$physical_pdk/gf180mcuD/libs.tech/klayout/tech/gf180mcu.map"
  },
  "library": "$physical_pdk/$library",
  "deck": {
    "path": {
      "path": $deck_path,
      "scope": "$deck_scope"
    }
  }
}
JSON
      ;;
    env-provenance)
      printf '%s\n' "$*" >> "$KLT_CALL_LOG"
      leak=( -e "$PDK_ROOT/" -e "$REPO_ROOT/" )
      [[ -s "$KLT_SCRATCH_LOG" ]] && leak+=( -e "$(cat "$KLT_SCRATCH_LOG")/" )
      if grep -F "${leak[@]}" "$3"; then
        echo "klt stub: a host-absolute path survived in $3" >&2
        return 1
      fi
      ;;
    *) echo "klt stub: unexpected call: $*" >&2; return 2 ;;
  esac
}
EOF

RUN_RC=0
record="$tree/flow/tile/records/synth.json"
pinned="$tree/flow/tile/netlist/logic_tile_routed_synth.v"
reported_netlist='// netlist the klt stub reported'
decoy_netlist='// decoy netlist the klt stub did not report'

# clean_outputs: forget the record, the netlist and the klt call log an
# earlier run left, as a fresh checkout has none of them
clean_outputs() {
  rm -rf "$tree/flow/tile/records" "$tree/flow/tile/netlist" "$work/klt-calls"
  rm -f "$work/klt-scratch"
}

# run_synth <write|check> [VAR=value ...] -> RUN_RC
#   The scratch writer in that mode, from the checkout, in a clean environment
#   plus the given assignments. Output in $work/stdout and $work/stderr.
run_synth() {
  local rc=0 mode="$1" args=()
  shift
  [[ "$mode" == check ]] && args=(--check)
  ( cd "$tree" && env -u PDK_ROOT -u CIEL_PDK_ROOT "HOME=$work/home" "PATH=$PATH" \
      "REPO_ROOT=$(git -C "$tree" rev-parse --show-toplevel)" "KLT_CALL_LOG=$work/klt-calls" "KLT_SCRATCH_LOG=$work/klt-scratch" \
      "REPORTED_NETLIST=$reported_netlist" "DECOY_NETLIST=$decoy_netlist" \
      "$@" timeout 30 bash flow/tile/run-synth.sh "${args[@]}" ) >"$work/stdout" 2>"$work/stderr" || rc=$?
  RUN_RC=$rc
}
run_writer() {  # run_writer [VAR=value ...] -> RUN_RC, from a fresh checkout
  clean_outputs
  run_synth write "$@"
}
run_check() { run_synth check "$@"; }

e2e_want='{
  "netlist_path": {
    "path": ".klt/synthesize/run-0/logic_tile_routed_synth.v",
    "scope": "repo"
  },
  "rtl": {
    "path": "rtl/common/logic_tile.v",
    "scope": "external"
  },
  "request": {
    "path": "flow/tile/synth.json"
  },
  "layer_map": {
    "path": "$PDK_ROOT/gf180mcuD/libs.tech/klayout/tech/gf180mcu.map"
  },
  "library": "$PDK_ROOT/gf180mcuD/libs.ref/gf180mcu_fd_sc_mcu7t5v0/lib/tt.lib",
  "deck": {
    "path": {
      "path": null,
      "scope": "external"
    }
  }
}'

# check_writer <label>
check_writer() {
  [[ $RUN_RC -eq 0 ]] || fail "run-synth.sh, $1: expected exit 0, got $RUN_RC: $(cat "$work/stderr")"
  [[ -f "$record" ]] || fail "run-synth.sh, $1: no record written"
  [[ "$(cat "$record")" == "$e2e_want" ]] \
    || fail "run-synth.sh, $1: unexpected record: $(cat "$record")"
  [[ "$(cat "$pinned" 2>/dev/null)" == "$reported_netlist" ]] \
    || fail "run-synth.sh, $1: the pinned netlist is not the one the response named"
  grep -qxF "env-provenance scan $record" "$work/klt-calls" \
    || fail "run-synth.sh, $1: the record was not provenance-scanned: $(cat "$work/klt-calls")"
}

# 10a. the PDK at the default install target, inside the checkout
run_writer
check_writer "checkout-local PDK"

# 10b. an external PDK: the same record
run_writer "PDK_ROOT=$external_pdk"
check_writer "external PDK"

# 10c. mktemp under the checkout ($TMPDIR): the scratch prefix still goes
mkdir -p "$tree/tmp"
run_writer "TMPDIR=$tree/tmp"
check_writer "scratch inside the checkout"

# 10d. a netlist the response does not name, newer than the reported one, in
# the run tree: the reported file is pinned, not the newest one
run_writer "KLT_DECOY=1"
check_writer "newer decoy in the run tree"

# 10e. the same decoy under --check: the committed netlist is compared with
# the reported file alone, and nothing is written either way
clean_outputs
mkdir -p "${pinned%/*}"
printf '%s\n' "$reported_netlist" > "$pinned"
run_check "KLT_DECOY=1"
[[ $RUN_RC -eq 0 ]] || fail "run-synth.sh --check, newer decoy: expected exit 0 against the reported netlist, got $RUN_RC: $(cat "$work/stderr")"
printf '%s\n' "$decoy_netlist" > "$pinned"
run_check "KLT_DECOY=1"
[[ $RUN_RC -eq 3 ]] || fail "run-synth.sh --check, newer decoy: expected exit 3 against a netlist other than the reported one, got $RUN_RC"
[[ ! -e "$tree/flow/tile/records" ]] || fail "run-synth.sh --check wrote a record"

# 10f. a response naming no netlist under the scratch root fails in both
# modes before anything is written, with a record and a netlist from an
# earlier run in place
prior_record='{"prior": "synth.json", "note": "recorded by an earlier run"}'
prior_netlist='// netlist pinned by an earlier run'
seed_outputs() {
  mkdir -p "${record%/*}" "${pinned%/*}"
  printf '%s\n' "$prior_record" > "$record"
  printf '%s\n' "$prior_netlist" > "$pinned"
  stat -c '%n %i %y' "$record" "$pinned" > "$work/seeded"
}
check_untouched() {
  [[ $RUN_RC -eq 1 ]] || fail "run-synth.sh, $1: expected exit 1, got $RUN_RC: $(cat "$work/stderr")"
  grep -q 'run-synth: .*netlist' "$work/stderr" \
    || fail "run-synth.sh, $1: no diagnostic naming the netlist: $(cat "$work/stderr")"
  [[ "$(cat "$record")" == "$prior_record" && "$(cat "$pinned")" == "$prior_netlist" ]] \
    || fail "run-synth.sh, $1: an earlier run's record or netlist was overwritten"
  stat -c '%n %i %y' "$record" "$pinned" | cmp -s - "$work/seeded" \
    || fail "run-synth.sh, $1: an earlier run's record or netlist was rewritten"
  [[ ! -e "$work/klt-calls" ]] \
    || fail "run-synth.sh, $1: writing went past the netlist selection: $(cat "$work/klt-calls")"
}
# unreadable: the file exists but this user cannot read it (not testable as root)
netlist_modes=(none dangling outside outside-link absolute)
[[ $(id -u) -eq 0 ]] || netlist_modes+=(unreadable)
for netlist_mode in "${netlist_modes[@]}"; do
  for mode in write check; do
    clean_outputs
    seed_outputs
    run_synth "$mode" "KLT_NETLIST=$netlist_mode"
    check_untouched "$mode, KLT_NETLIST=$netlist_mode"
  done
done

# ---------------------------------------------------------------- 11. PDK deck parity through the smoke writer
smoke="$tree/flow/smoke"
mkdir -p "$smoke"/{mcu7t5v0,mcu9t5v0,records}
cp "$root/flow/smoke/run-smoke.sh" "$smoke/"
cat > "$tree/flow/klt.sh" <<'EOF'
klt() {
  case "$1" in
    synthesize)
      touch smoke_lut4_synth.v
      printf '{"netlist_path":{"path":"flow/smoke/%s/smoke_lut4_synth.v","scope":"repo"}}\n' \
        "${PWD##*/}" ;;
    place-and-route) cat "$PAR_FIXTURE" ;;
    env-provenance) return 0 ;;
    *) return 2 ;;
  esac
}
EOF
for install in local external; do
  pdk="$tree/flow/.pdk-root"
  [[ "$install" == external ]] && pdk="$external_pdk"
  rm -f "$smoke/records/"*.par.json
  PDK_ROOT="$pdk" PAR_FIXTURE="$work/$install.json" bash "$smoke/run-smoke.sh" > "$work/stdout" \
    || fail "run-smoke.sh with $install PDK"
  for lib in mcu7t5v0 mcu9t5v0; do
    cmp "$smoke/records/$lib.par.json" "$work/external.json" \
      || fail "run-smoke.sh: $install PDK changed $lib deck provenance"
  done
done

# ---------------------------------------------------------------- 12. item 5 timing replay
# Issue #193: `anatomy` hands STA the committed single-corner request, which
# the item 5 findings cite, with the DEF and the one SPEF it names; no other
# phase copies anything from measurements/item5-24um. The fixture's 15-corner
# template, which the anatomy request was once derived from, is edited, so a
# replay that still derived the request would not reproduce the committed one.
replay=measurements/item5-timing-iteration
reqs="$replay/requests"
um24=measurements/item5-24um
spef="$um24/logic_tile_routed.spef"
mkdir -p "$tree/$reqs" "$tree/measurements" "$tree/layout"
cp "$root/$replay/run-all.sh" "$tree/$replay/"
cp "$root/$reqs/sta-v0.request.json" "$root/$reqs/sta-anatomy.request.json" "$tree/$reqs/"
cp -r "$root/$um24" "$tree/measurements/"
cp "$root/layout/logic_tile_routed.def" "$tree/layout/"
anatomy_period="$(jq -er '.constraints.clock_period_ns' "$root/$reqs/sta-anatomy.request.json")"
jq --argjson period "$anatomy_period" '.constraints.clock_period_ns = $period + 1' \
  "$root/$um24/sta-spef.request.json" > "$tree/$um24/sta-spef.request.json"
jq -e --argjson period "$anatomy_period" '.constraints.clock_period_ns != $period' \
  "$tree/$um24/sta-spef.request.json" >/dev/null \
  || fail "fixture: the template period is not distinct from the committed anatomy period; the test could not tell a derived request from the committed one"
# klt stub for `sta`: the request it was given is saved to $KLT_STA_REQUEST,
# and the engine stdout it preserves under .klt/ carries the delay-fingerprint
# blocks the anatomy phase transcribes.
cat > "$tree/flow/klt.sh" <<'EOF'
klt() {
  [[ "$1" == sta ]] || return 2
  cp "$2" "$KLT_STA_REQUEST"
  logs="$(dirname "$2")/.klt/sta/run-0/openroad-logs/run-0"
  mkdir -p "$logs"
  printf '%s\n' 'KLT_STA_DELAY_PRE_BEGIN' 'Startpoint: cfg[132] (input)' 'KLT_STA_DELAY_PRE_END' \
    'KLT_STA_DELAY_POST_BEGIN' 'Startpoint: cfg[132] (input) gf180mcu_fd_sc_mcu7t5v0' \
    'KLT_STA_DELAY_POST_END' > "$logs/stdout.log"
  jq -n --arg tree "$(git rev-parse --show-toplevel)" --arg pdk "$PDK_ROOT" \
    '{status:"ok", def:($tree + "/layout/logic_tile_routed.def"),
      lib:($pdk + "/cells.lib"), sibling:($pdk + "-old/info")}'
}
EOF
# run_replay <tree-name> <phase> -> a fresh scratch tree, built from an
# unrelated working directory
run_replay() {
  ( cd "$work" && PDK_ROOT=pdk.v1 KLT_STA_REQUEST="$work/sta-request.json" \
      bash "$tree/$replay/run-all.sh" "$1" "$2" ) > "$work/stdout"
}

run_replay 'trial[1]' anatomy
trial="$work/trial[1]"
cmp -s "$work/sta-request.json" "$root/$reqs/sta-anatomy.request.json" \
  || fail "anatomy did not hand STA the committed request: $(cat "$work/sta-request.json")"
cmp -s "$trial/layout/logic_tile_routed.def" "$root/layout/logic_tile_routed.def" \
  || fail "anatomy DEF is not the committed one"
cmp -s "$trial/$spef" "$root/$spef" || fail "anatomy SPEF is not the committed one"
[[ "$(ls -A "$trial/$um24")" == "${spef##*/}" ]] \
  || fail "anatomy staged more than its SPEF from item5-24um: $(ls -A "$trial/$um24")"
[[ "$(git -C "$trial" ls-files -- "$um24")" == "$spef" ]] \
  || fail "anatomy did not stage its SPEF in the scratch tree's git index: $(git -C "$trial" ls-files -- "$um24")"

run_replay 'trial[2]' control
record="$work/trial[2]/$replay/reports/v0/sta-lef-only.report.json"
jq -e --arg sibling "$(cd "$external_pdk" && pwd -P)-old/info" \
  '.def == "layout/logic_tile_routed.def" and .lib == "$PDK_ROOT/cells.lib" and .sibling == $sibling' \
  "$record" >/dev/null || fail "item 5 replay paths: $(cat "$record")"
[[ ! -e "$work/trial[2]/$um24" ]] \
  || fail "control copied item5-24um into the scratch tree: $(ls "$work/trial[2]/$um24")"

# ---------------------------------------------------------------- 13. item 5 timing summary
# Issue #320: `summary` reports what a tree already holds, so it runs before
# the pinned PDK and klt are resolved and before the scratch tree is built. It
# must work from a copy that is not in any Git checkout, with no PDK at all,
# against the committed reports, and must leave the tree exactly as found --
# no git index, no copied requests, not one byte written. With no reports
# directory it must fail, naming it, and create no tree.
standalone="$work/standalone"
mkdir -p "$standalone" "$work/summary-tree/$replay"
cp "$root/$replay/run-all.sh" "$standalone/"
cp -r "$root/$replay/reports" "$work/summary-tree/$replay/"
# inventory <dir> -> every entry under <dir> and the hash of every file
inventory() { ( cd "$1" && find . | sort && find . -type f -exec sha256sum {} + | sort ); }
inventory "$work/summary-tree" > "$work/summary-before"
# run_summary <tree> -> run the standalone copy from an unrelated cwd
run_summary() {
  ( cd "$work" && PDK_ROOT="$work/no-such-pdk" bash "$standalone/run-all.sh" "$1" summary ) \
    > "$work/stdout" 2> "$work/stderr"
}
run_summary summary-tree || fail "summary did not run PDK-free: $(cat "$work/stderr")"
cat > "$work/summary-expected" <<'EOF'
{"variant": "anatomy", "spef": {"worst_corner": "ss_125C_1v62", "wns_ns": -25.9176, "tns_worst_corner_ns": -468.886, "setup_violations_total": 20, "failing_corners": 1, "worst_hold_ns": 0.4179}}
{"variant": "v0", "lef": {"worst_corner": "ss_125C_1v62", "wns_ns": -25.4122, "tns_worst_corner_ns": -465.406, "setup_violations_total": 40, "failing_corners": 2, "worst_hold_ns": 0.03117}}
{"variant": "v1", "core_area_um2": 11261.4, "utilization_pct": 62.4172, "route_drc": 0, "cell_area_um2": 6497.792, "cells": 193, "lef": {"worst_corner": "ss_125C_1v62", "wns_ns": -25.067, "tns_worst_corner_ns": -458.854, "setup_violations_total": 40, "failing_corners": 2, "worst_hold_ns": 0.03117}}
{"variant": "v2", "core_area_um2": 11261.4, "utilization_pct": 64.3275, "route_drc": 0, "lef": {"worst_corner": "ss_125C_1v62", "wns_ns": -25.4122, "tns_worst_corner_ns": -465.406, "setup_violations_total": 40, "failing_corners": 2, "worst_hold_ns": 0.03117}}
{"variant": "v3", "core_area_um2": 11261.4, "utilization_pct": 62.4172, "route_drc": 0, "lef": {"worst_corner": "ss_125C_1v62", "wns_ns": -25.067, "tns_worst_corner_ns": -458.854, "setup_violations_total": 40, "failing_corners": 2, "worst_hold_ns": 0.03117}}
{"variant": "v4", "core_area_um2": 11261.4, "utilization_pct": 68.1287, "route_drc": 0, "lef": {"worst_corner": "ss_125C_1v62", "wns_ns": -22.5061, "tns_worst_corner_ns": -407.995, "setup_violations_total": 40, "failing_corners": 2, "worst_hold_ns": 0.03117}}
{"variant": "v5", "core_area_um2": 11261.4, "utilization_pct": 65.653, "route_drc": 0, "lef": {"worst_corner": "ss_125C_1v62", "wns_ns": -22.3901, "tns_worst_corner_ns": -403.071, "setup_violations_total": 40, "failing_corners": 2, "worst_hold_ns": 0.03117}}
{"variant": "v6", "core_area_um2": 11261.4, "utilization_pct": 78.3709, "route_drc": 0, "cell_area_um2": 8419.2192, "cells": 193, "lef": {"worst_corner": "ss_125C_1v62", "wns_ns": -19.8516, "tns_worst_corner_ns": -340.794, "setup_violations_total": 40, "failing_corners": 2, "worst_hold_ns": 0.02831}, "spef": {"worst_corner": "ss_125C_1v62", "wns_ns": -20.0294, "tns_worst_corner_ns": -343.412, "setup_violations_total": 40, "failing_corners": 2, "worst_hold_ns": 0.03416}}
EOF
sed '$d' "$work/stdout" | cmp - "$work/summary-expected" \
  || fail "summary rows differ from the committed reports': $(head -c 400 "$work/stdout")"
[[ "$(wc -l < "$work/stdout")" -eq 9 ]] || fail "summary printed extra lines: $(cat "$work/stdout")"
[[ "$(tail -n1 "$work/stdout")" =~ ^\[[0-9TZ:-]+\]\ phase\ summary\ \ done$ ]] \
  || fail "summary lost its completion message: $(tail -n1 "$work/stdout")"
[[ ! -e "$work/summary-tree/.git" ]] || fail "summary created a git index in the tree"
[[ ! -e "$work/summary-tree/$replay/requests" ]] || fail "summary copied the requests into the tree"
inventory "$work/summary-tree" > "$work/summary-after"
cmp "$work/summary-before" "$work/summary-after" || fail "summary wrote into the tree"

summary_status=0
run_summary no-reports-tree || summary_status=$?
[[ "$summary_status" -eq 2 ]] || fail "summary without reports exited $summary_status (expected 2)"
[[ ! -s "$work/stdout" ]] || fail "summary without reports wrote to stdout: $(cat "$work/stdout")"
diff -u <(echo "::error::summary found no reports directory at no-reports-tree/$replay/reports") "$work/stderr" \
  || fail "summary without reports did not report one clear error"
[[ ! -e "$work/no-reports-tree" ]] || fail "summary without reports created its tree"

# ---------------------------------------------------------------- 14. ERC report write failure
cp "$root/layout/run-erc.sh" "$tree/layout/"
cat > "$tree/flow/klt.sh" <<'EOF'
klt() {
  [[ "$1" == erc ]] || return 2
  [[ "$2" != --validate-spec ]] || return 0
  printf '%s\n' "$ERC_REPORT"
  return "$ERC_EXIT"
}
EOF
(
  cd "$work"
  erc_args=(tile.gds tile supply.json erc.json)
  clean_erc='{"erc_status":"clean"}'
  ERC_REPORT="$clean_erc" ERC_EXIT=4 bash "$tree/layout/run-erc.sh" "${erc_args[@]}" > stdout \
    || fail "run-erc.sh rejected a clean exit 4"
  [[ "$(<erc.json)" == "$clean_erc" ]] || fail "run-erc.sh did not write the clean report"

  # Noclobber forces a redirection failure even for a privileged test user.
  violations='{"erc_status":"violations"}'
  if LC_ALL=C ERC_REPORT="$violations" ERC_EXIT=3 \
      bash -C "$tree/layout/run-erc.sh" "${erc_args[@]}" > stdout 2> stderr; then
    fail "run-erc.sh accepted a stale clean report after a failed write"
  fi
  [[ "$(<stderr)" == *"cannot overwrite existing file"* ]] \
    || fail "fixture: the ERC redirection did not fail as expected: $(<stderr)"
  [[ "$(<erc.json)" == "$clean_erc" ]] || fail "run-erc.sh changed the stale report"

  if ERC_REPORT="$violations" ERC_EXIT=3 bash "$tree/layout/run-erc.sh" "${erc_args[@]}" > stdout; then
    fail "run-erc.sh accepted ERC violations"
  fi
  [[ "$(<erc.json)" == "$violations" ]] || fail "run-erc.sh did not write the violations report"
)

echo "ok"
