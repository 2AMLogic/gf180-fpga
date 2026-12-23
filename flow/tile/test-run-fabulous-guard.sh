#!/usr/bin/env bash
# PDK-free, network-free regression test for the vendored-input guard in
# flow/tile/run-fabulous.sh (issue #196): the success record may only be
# written when every original vendored file survives the generator run
# byte-identical. The fixtures use a stub generator (uvx on PATH) and a
# scratch flow/klt.sh. Nothing is fetched and no PDK is read. A failing
# generator (issue #315) must run once and leave its exit status and the
# tail of its output on the wrapper's stderr, and no record.
#
# The same harness covers the FABulous environment pin (issue #336): the
# wrapper must run the generator under uv's constraint file for FABulous's
# dependencies (flow/fabulous-constraints.txt, by absolute path), print the
# librelane the environment resolved next to the recorded pin, and write no
# record from an environment whose librelane is not the recorded one; the
# record it does write names the resolved version and the recorded pin in its
# header (issue #339).
#
#   flow/tile/test-run-fabulous-guard.sh
#
# The wrapper is copied into a scratch tree and the copy is the one
# exercised, because it derives both the vendored tree and the record
# directory from its own location.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

mkdir -p "$work/flow/tile" "$work/bin" "$work/rtl/common/fabulous/.FABulous" \
  "$work/rtl/common/fabulous/Tile"
cp "$root/flow/tile/run-fabulous.sh" "$work/flow/tile/"
cp "$root/flow/fabulous-constraints.txt" "$work/flow/"
constraints="$work/flow/fabulous-constraints.txt"
pin="$(sed -n 's/^librelane==//p' "$constraints")"
[[ -n $pin ]] || fail "flow/fabulous-constraints.txt records no librelane== pin"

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
# counted in FAB_CALL_LOG (`generator`, or `probe` for the wrapper's own
# read-back of the environment's librelane, issue #336) and the
# UV_CONSTRAINT it ran under is kept in FAB_CONSTRAINT_LOG. The probe answers
# FAB_STUB_LIBRELANE, or fails with FAB_STUB_PROBE_FAIL on stderr when that
# is set. `fail` writes 200 lines to stdout and one error to stderr, then
# exits FAB_STUB_FAIL_RC; `quiet` exits the same way with no output.
cat > "$work/bin/uvx" <<'EOF'
#!/usr/bin/env bash
set -u
log=""
prev=""
what="probe"
for a in "$@"; do
  [[ "$prev" == "--log" ]] && log="$a"
  [[ "$prev" == FABulous-FPGA==* ]] && [[ "$a" == FABulous ]] && what="generator"
  prev="$a"
done
printf '%s\n' "$what" >> "${FAB_CALL_LOG:-/dev/null}"
printf '%s\n' "${UV_CONSTRAINT-unset}" >> "${FAB_CONSTRAINT_LOG:-/dev/null}"
if [[ "$what" == probe ]]; then
  if [[ -n "${FAB_STUB_PROBE_FAIL:-}" ]]; then
    echo "uvx stub: $FAB_STUB_PROBE_FAIL" >&2
    exit 9
  fi
  echo "${FAB_STUB_LIBRELANE-3.0.20}"
  exit 0
fi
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

record="$work/flow/tile/records/fabulous-gen.txt"
RUN_RC=0

# run_wrapper <FAB_STUB_MODE> [the generator's exit status in the fail and
# quiet modes]. FAB_STUB_LIBRELANE and FAB_STUB_PROBE_FAIL reach the stub's
# probe through the environment.
run_wrapper() {
  local rc=0
  rm -rf "$work/flow/tile/records" "$work/klt-calls" "$work/fab-calls" "$work/fab-constraints"
  ( cd "$work" &&
    FAB_STUB_MODE="$1" FAB_STUB_FAIL_RC="${2:-1}" FAB_CALL_LOG="$work/fab-calls" \
    FAB_CONSTRAINT_LOG="$work/fab-constraints" \
    KLT_CALL_LOG="$work/klt-calls" \
    PATH="$work/bin:$PATH" timeout 5 bash flow/tile/run-fabulous.sh ) \
    >"$work/stdout" 2>"$work/stderr" || rc=$?
  RUN_RC=$rc
}
calls_of() { [[ -f "$work/fab-calls" ]] || { echo 0; return; }; grep -c "^$1\$" "$work/fab-calls" || true; }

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
calls="$(calls_of generator)"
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

# 12. the FABulous environment pin (issue #336): the generator runs under
#     UV_CONSTRAINT, an absolute path to flow/fabulous-constraints.txt, and the
#     wrapper prints the librelane the environment resolved next to the
#     recorded pin; a resolved run still writes its record
run_wrapper clean
[[ $RUN_RC -eq 0 ]] || fail "constrained environment: expected exit 0, got $RUN_RC: $(cat "$work/stderr")"
[[ -f $record ]] || fail "constrained environment: no record written"
[[ "$(sort -u < "$work/fab-constraints")" == "$constraints" ]] \
  || fail "constrained environment: uvx did not all run under UV_CONSTRAINT=$constraints: $(sort -u < "$work/fab-constraints")"
[[ "$(calls_of probe)" -eq 1 ]] || fail "constrained environment: the environment was probed $(calls_of probe) times, want 1"
grep -qx "run-fabulous: FABulous 2.2.0 resolves librelane $pin (recorded $pin)" "$work/stderr" \
  || fail "constrained environment: stderr does not print the resolved librelane: $(cat "$work/stderr")"
grep -qxF "# librelane $pin (recorded $pin, flow/fabulous-constraints.txt)" "$record" \
  || fail "constrained environment: the record header does not name the resolved librelane and the recorded pin: $(head -n 4 "$record")"

# 13. a generator failure still reports the generator's own exit status after
#     the librelane line (the fleet keeps both in logs/fabulous.txt)
run_wrapper fail 7
[[ $RUN_RC -eq 1 ]] || fail "constrained failure: expected exit 1, got $RUN_RC"
grep -q "resolves librelane $pin (recorded $pin)" "$work/stderr" || fail "constrained failure: no librelane line"
grep -q "generator failed (FABulous 2.2.0): exit 7" "$work/stderr" || fail "constrained failure: the generator's failure is not reported"

# 14. a resolved librelane off the record: the generator is not run, no
#     record, and both versions are named
FAB_STUB_LIBRELANE=3.1.0 run_wrapper clean
[[ $RUN_RC -eq 3 ]] || fail "off-record librelane: expected exit 3, got $RUN_RC: $(cat "$work/stderr")"
[[ ! -e $record ]] || fail "off-record librelane: record written"
[[ "$(calls_of generator)" -eq 0 ]] || fail "off-record librelane: the generator ran under librelane 3.1.0"
grep -qx "run-fabulous: FABulous 2.2.0 resolves librelane 3.1.0 (recorded $pin)" "$work/stderr" \
  || fail "off-record librelane: stderr does not print the resolved librelane: $(cat "$work/stderr")"

# 15. a librelane that cannot be read back does not stop the generator (its
#     own failure is still the wrapper's report), but certifies no record
FAB_STUB_PROBE_FAIL="no solution found" run_wrapper fail 7
[[ $RUN_RC -eq 1 ]] || fail "unreadable librelane, failing generator: expected exit 1, got $RUN_RC"
grep -qx 'run-fabulous: generator failed (FABulous 2.2.0): exit 7; its last 60 output lines:' "$work/stderr" \
  || fail "unreadable librelane, failing generator: the generator's failure is not reported: $(cat "$work/stderr")"
[[ ! -e $record ]] || fail "unreadable librelane, failing generator: record written"
FAB_STUB_PROBE_FAIL="no solution found" run_wrapper clean
[[ $RUN_RC -eq 3 ]] || fail "unreadable librelane: expected exit 3, got $RUN_RC: $(cat "$work/stderr")"
[[ ! -e $record ]] || fail "unreadable librelane: record written"
grep -qx "run-fabulous: FABulous 2.2.0 resolves librelane unknown (recorded $pin)" "$work/stderr" \
  || fail "unreadable librelane: stderr does not say the version is unknown: $(cat "$work/stderr")"

# 16. no constraint file, or one without the librelane pin: the generator is
#     not run (it would run unconstrained) and no record is written
mv "$constraints" "$constraints.part"
run_wrapper clean
[[ $RUN_RC -eq 3 ]] || fail "missing constraint file: expected exit 3, got $RUN_RC"
[[ "$(calls_of generator)" -eq 0 ]] || fail "missing constraint file: the generator ran unconstrained"
[[ ! -e $record ]] || fail "missing constraint file: record written"
grep -q "run-fabulous: $constraints must exist and record one librelane==" "$work/stderr" \
  || fail "missing constraint file: stderr does not name the constraint file: $(cat "$work/stderr")"
: > "$constraints"
run_wrapper clean
[[ $RUN_RC -eq 3 ]] || fail "constraint file without a pin: expected exit 3, got $RUN_RC"
[[ "$(calls_of generator)" -eq 0 ]] || fail "constraint file without a pin: the generator ran unconstrained"
[[ ! -e $record ]] || fail "constraint file without a pin: record written"
grep -q "run-fabulous: $constraints must exist and record one librelane==" "$work/stderr" \
  || fail "constraint file without a pin: stderr does not name the constraint file: $(cat "$work/stderr")"
mv -f "$constraints.part" "$constraints"
[[ "$(sed -n 's/^librelane==//p' "$constraints")" == "$pin" ]] || fail "constraint file not restored"

echo "ok"
