#!/usr/bin/env bash
# PDK-free, network-free regression test for the vendored-input guard in
# flow/tile/run-fabulous.sh (issue #196): the success record may only be
# written when every original vendored file survives the generator run
# byte-identical. The fixtures use a stub generator (uvx on PATH) and a
# scratch flow/klt.sh. Nothing is fetched and no PDK is read. A failing
# generator (issue #315) must run once and leave its exit status and the
# tail of its output on the wrapper's stderr, and no record.
#
#   flow/tile/test-run-fabulous-guard.sh
#
# The wrapper is copied into a scratch tree and the copy is the one
# exercised, because it derives both the vendored tree and the record
# directory from its own location.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT

mkdir -p "$work/flow/tile" "$work/bin" "$work/rtl/common/fabulous/.FABulous" \
  "$work/rtl/common/fabulous/Tile"
cp "$root/flow/tile/run-fabulous.sh" "$work/flow/tile/"

# fixture vendored description: nested directories, a dotfile, an empty file
# and a filename with spaces, so the guard's file walk covers more than the
# flat case
printf "FAB_PROJ_VERSION='2.2.0'\n" > "$work/rtl/common/fabulous/.FABulous/.env"
printf 'fabric grid\n' > "$work/rtl/common/fabulous/fabric.csv"
printf 'FABulous script\n' > "$work/rtl/common/fabulous/FABulous.tcl"
printf 'PE_clb\n' > "$work/rtl/common/fabulous/Tile/PE_clb.txt"
: > "$work/rtl/common/fabulous/empty.cfg"
printf 'space\n' > "$work/rtl/common/fabulous/a file with spaces.txt"

# klt stub: records every call; the wrapper must scan the record it writes
cat > "$work/flow/klt.sh" <<'EOF'
klt() { printf '%s\n' "$*" >> "${KLT_CALL_LOG:-/dev/null}"; }
EOF

# FABulous stub: the wrapper has already copied the vendored tree to $PWD;
# FAB_STUB_MODE decides what the "generator" does to it. Every call is
# counted in FAB_CALL_LOG. `fail` writes 200 lines to stdout and one error
# to stderr, then exits FAB_STUB_FAIL_RC; `quiet` exits the same way with no
# output.
cat > "$work/bin/uvx" <<'EOF'
#!/usr/bin/env bash
set -u
log=""
prev=""
for a in "$@"; do
  [[ "$prev" == "--log" ]] && log="$a"
  prev="$a"
done
printf 'call\n' >> "${FAB_CALL_LOG:-/dev/null}"
printf 'INFO | Running at: %s\n' "$PWD" > "$log"
printf '%s\n' "${PYTHONHASHSEED-unset}" > "${FAB_SEED_LOG:-/dev/null}"
case "${FAB_STUB_MODE:-clean}" in
  clean) ;;
  extra) mkdir generated && printf 'new output\n' > generated/new_file.v ;;
  edit) printf 'mutated\n' >> fabric.csv ;;
  remove) rm .FABulous/.env ;;
  swap) rm empty.cfg && mkdir empty.cfg ;;
  fifo) rm empty.cfg && mkfifo empty.cfg ;;
  fail) for i in $(seq 1 200); do echo "out $i"; done
        echo "ModuleNotFoundError: No module named 'tkinter'" >&2
        exit "${FAB_STUB_FAIL_RC:-1}" ;;
  quiet) exit "${FAB_STUB_FAIL_RC:-1}" ;;
  *) echo "uvx stub: unknown FAB_STUB_MODE '$FAB_STUB_MODE'" >&2; exit 2 ;;
esac
exit 0
EOF
chmod +x "$work/bin/uvx"

fail() { echo "FAIL: $*" >&2; exit 1; }
record="$work/flow/tile/records/fabulous-gen.txt"
RUN_RC=0

# run_wrapper <FAB_STUB_MODE> [the generator's exit status in the fail and
# quiet modes]
run_wrapper() {
  local rc=0
  rm -rf "$work/flow/tile/records" "$work/klt-calls" "$work/fab-calls"
  ( cd "$work" &&
    FAB_STUB_MODE="$1" FAB_STUB_FAIL_RC="${2:-1}" FAB_CALL_LOG="$work/fab-calls" \
    KLT_CALL_LOG="$work/klt-calls" \
    PATH="$work/bin:$PATH" timeout 5 bash flow/tile/run-fabulous.sh ) \
    >"$work/stdout" 2>"$work/stderr" || rc=$?
  RUN_RC=$rc
}

# 1. inputs byte-identical: accept, write the record, scan it
run_wrapper clean
[[ $RUN_RC -eq 0 ]] || fail "identical inputs: expected exit 0, got $RUN_RC: $(cat "$work/stderr")"
[[ -f $record ]] || fail "identical inputs: no record written"
grep -q 'no vendored file differs' "$record" || fail "identical inputs: record lacks the success line"
grep -qx 'env-provenance scan .*fabulous-gen.txt' "$work/klt-calls" || fail "identical inputs: record not provenance-scanned"

# 2. identical inputs plus a generated file: still accept
run_wrapper extra
[[ $RUN_RC -eq 0 ]] || fail "extra generated file: expected exit 0, got $RUN_RC: $(cat "$work/stderr")"
[[ -f $record ]] || fail "extra generated file: no record written"

# 3. an original edited by the run: reject before the record
run_wrapper edit
[[ $RUN_RC -eq 3 ]] || fail "edited input: expected exit 3, got $RUN_RC: $(cat "$work/stderr")"
[[ ! -e $record ]] || fail "edited input: record written despite the change"
grep -q 'vendored input changed: fabric.csv' "$work/stderr" || fail "edited input: stderr does not name the changed file: $(cat "$work/stderr")"

# 4. an original removed by the run: reject before the record
run_wrapper remove
[[ $RUN_RC -eq 3 ]] || fail "removed input: expected exit 3, got $RUN_RC: $(cat "$work/stderr")"
[[ ! -e $record ]] || fail "removed input: record written despite the removal"
grep -q 'vendored input missing after the run: .FABulous/.env' "$work/stderr" || fail "removed input: stderr does not name the missing file: $(cat "$work/stderr")"

# 5. an original that can no longer be compared (a directory in its place)
run_wrapper swap
[[ $RUN_RC -eq 3 ]] || fail "uncomparable input: expected exit 3, got $RUN_RC: $(cat "$work/stderr")"
[[ ! -e $record ]] || fail "uncomparable input: record written"
grep -q 'cannot be compared: empty.cfg' "$work/stderr" || fail "uncomparable input: stderr does not name the file: $(cat "$work/stderr")"

# 6. a FIFO must be rejected before cmp opens it and blocks
run_wrapper fifo
[[ $RUN_RC -eq 3 ]] || fail "FIFO input: expected exit 3, got $RUN_RC"
[[ ! -e $record ]] || fail "FIFO input: record written"
grep -q 'cannot be compared: empty.cfg' "$work/stderr" || fail "FIFO input: stderr does not name the file"

# 7. simulate a partial file walk, independent of the user's permissions
cat > "$work/bin/find" <<'EOF'
#!/usr/bin/env bash
printf '%s\0' "$1/fabric.csv"
exit 1
EOF
chmod +x "$work/bin/find"
run_wrapper clean
[[ $RUN_RC -eq 3 ]] || fail "incomplete file walk: expected exit 3, got $RUN_RC"
[[ ! -e $record ]] || fail "incomplete file walk: record written"
rm "$work/bin/find"

# 8. a failing copy can leave a usable project behind
cat > "$work/bin/cp" <<'EOF'
#!/usr/bin/env bash
command -p cp "$@"
exit 1
EOF
chmod +x "$work/bin/cp"
run_wrapper clean
[[ $RUN_RC -eq 3 ]] || fail "failed copy: expected exit 3, got $RUN_RC"
[[ ! -e $record ]] || fail "failed copy: record written"
rm "$work/bin/cp"

# 9. the generator sees a pinned PYTHONHASHSEED whatever the caller exports,
#    and the record names the pin
for caller in unset 1 random; do
  rm -f "$work/seen-seed"
  rc=0
  rm -rf "$work/flow/tile/records"
  ( cd "$work" && unset PYTHONHASHSEED && \
    if [[ $caller != unset ]]; then export PYTHONHASHSEED=$caller; fi && \
    FAB_SEED_LOG="$work/seen-seed" KLT_CALL_LOG="$work/klt-calls" \
    PATH="$work/bin:$PATH" timeout 5 bash flow/tile/run-fabulous.sh ) \
    >"$work/stdout" 2>"$work/stderr" || rc=$?
  [[ $rc -eq 0 ]] || fail "caller seed $caller: expected exit 0, got $rc: $(cat "$work/stderr")"
  [[ "$(cat "$work/seen-seed")" == 0 ]] || fail "caller seed $caller: generator saw PYTHONHASHSEED=$(cat "$work/seen-seed"), want 0"
  grep -q '^# PYTHONHASHSEED=0 ' "$record" || fail "caller seed $caller: record header does not name the pin"
done

# 10. the generator fails (issue #315): it runs once, and the wrapper reports
#     its own exit status and the tail of both its output streams (the last 60
#     lines, no more) before exiting 1; no record is written
run_wrapper fail 7
[[ $RUN_RC -eq 1 ]] || fail "generator failure: expected exit 1, got $RUN_RC"
[[ ! -e $record ]] || fail "generator failure: record written"
calls="$(wc -l < "$work/fab-calls")"
[[ $calls -eq 1 ]] || fail "generator failure: the generator ran $calls times, want 1"
grep -qx 'run-fabulous: generator failed (FABulous 2.2.0): exit 7; its last 60 output lines:' "$work/stderr" \
  || fail "generator failure: stderr does not report the generator's exit status: $(cat "$work/stderr")"
grep -q "No module named 'tkinter'" "$work/stderr" || fail "generator failure: stderr does not keep the generator's error"
grep -qx 'out 142' "$work/stderr" || fail "generator failure: the tail does not start 60 lines from the end"
! grep -qx 'out 141' "$work/stderr" || fail "generator failure: the tail is longer than 60 lines"
[[ ! -s "$work/stdout" ]] || fail "generator failure: the wrapper wrote to stdout"

# 11. the generator fails without writing anything: the wrapper says so
run_wrapper quiet 1
[[ $RUN_RC -eq 1 ]] || fail "silent generator failure: expected exit 1, got $RUN_RC"
[[ ! -e $record ]] || fail "silent generator failure: record written"
grep -qx 'run-fabulous: generator failed (FABulous 2.2.0): exit 1; it wrote no output' "$work/stderr" \
  || fail "silent generator failure: stderr does not say the generator was silent: $(cat "$work/stderr")"

echo "ok"
