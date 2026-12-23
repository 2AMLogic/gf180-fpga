#!/usr/bin/env bash
# PDK-free, network-free regression test for the FABulous environment handling
# in flow/blinky.sh (issue #336). The wrapper must
#   * hand the staged flow uv's constraint file for FABulous's dependencies by
#     absolute path (the staged scripts change directory),
#   * have the staged flow rebuild a fab-venv kept from an earlier run whose
#     librelane is off the record, and leave one that is on it alone,
#   * print the librelane the staged flow resolved next to the recorded pin --
#     after a failed staged run too, keeping that run's exit status -- and
#   * write no record from a staged run that used another librelane, and name
#     the resolved version and the recorded pin in the record it does write
#     (issue #339).
#
#   flow/test-blinky.sh
#
# The wrapper is copied into a scratch tree and the copy is the one exercised,
# because it derives the staged layout and the record directory from its own
# location. The stamped flow (flow/common/), the pins and every tool but
# python3 (the record step runs it) are stubs: nothing is downloaded or
# simulated.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

mkdir -p "$work/flow/common" "$work/bin" "$work/rtl/common" "$work/verification/common"
cp "$root/flow/blinky.sh" "$root/flow/fabulous-constraints.txt" "$work/flow/"
cp "$root/reuse.lock.json" "$work/"
constraints="$work/flow/fabulous-constraints.txt"
pin="$(sed -n 's/^librelane==//p' "$constraints")"
[[ -n $pin ]] || fail "flow/fabulous-constraints.txt records no librelane== pin"
record="$work/flow/records/blinky.json"

# stub pins: the wrapper sources the stamped flow/common/tool_versions.sh for
# the RECORDED_* values it hands its record step
cat > "$work/flow/common/tool_versions.sh" <<'EOF'
RECORDED_OSS_CAD_TARBALL=stub-oss-cad-suite.tgz
RECORDED_OSS_CAD_TAG=stub
RECORDED_OSS_CAD_SHA256=stub
RECORDED_YOSYS_VERSION=0.0-stub
RECORDED_NEXTPNR_VERSION=nextpnr-0.0-stub
RECORDED_FABULOUS_VERSION=2.2.0
EOF

# stub for the stamped flow/common/blinky.sh. It reports what it was handed,
# then either rebuilds the FABulous venv -- where the real flow/fabulous.sh
# puts it, <staged tree>/flow/build/fab-venv -- with a python that prints
# FAB_STUB_LIBRELANE, or, with FAB_STUB_KEEP_VENV=1, reuses the one it found,
# as the real flow does while FABulous's version matches its pin. It exits
# with FAB_STUB_RC.
cat > "$work/flow/common/blinky.sh" <<'EOF'
#!/usr/bin/env bash
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
venv="$repo/flow/build/fab-venv"
{
  echo "UV_CONSTRAINT=${UV_CONSTRAINT-unset}"
  if [[ -f "${UV_CONSTRAINT:-}" ]]; then echo "constraint file: present"; else echo "constraint file: missing"; fi
  if [[ -e "$venv/earlier-run" ]]; then echo "venv: reused"; else echo "venv: rebuilt"; fi
} > "$FAB_STUB_SEEN"
if [[ "${FAB_STUB_KEEP_VENV:-0}" != 1 ]]; then
  rm -rf "$venv"; mkdir -p "$venv/bin"
  printf '#!/usr/bin/env bash\necho "%s"\n' "$FAB_STUB_LIBRELANE" > "$venv/bin/python"
  chmod +x "$venv/bin/python"
fi
exit "${FAB_STUB_RC:-0}"
EOF
chmod +x "$work/flow/common/blinky.sh"

# every tool the wrapper checks for but python3
for t in uv curl tar sha256sum timeout iverilog vvp; do
  printf '#!/usr/bin/env bash\nexit 0\n' > "$work/bin/$t"
done
chmod +x "$work/bin/"*

venv="$work/flow/build/stage/flow/build/fab-venv"
RUN_RC=0

# reset: no stage, no record, no report from the staged flow
reset() { rm -rf "$work/flow/build" "$work/flow/records" "$work/seen"; }

# seed_venv <librelane its python reports>: a fab-venv as an earlier run left it
seed_venv() {
  mkdir -p "$venv/bin"
  printf '#!/usr/bin/env bash\necho "%s"\n' "$1" > "$venv/bin/python"
  chmod +x "$venv/bin/python"
  : > "$venv/earlier-run"
}

# run_wrapper [VAR=value ...]: the wrapper, from the scratch tree
run_wrapper() {
  local rc=0
  ( cd "$work" &&
    env PATH="$work/bin:$PATH" FAB_STUB_SEEN="$work/seen" "$@" bash flow/blinky.sh ) \
    >"$work/stdout" 2>"$work/stderr" || rc=$?
  RUN_RC=$rc
}
seen() { cat "$work/seen" 2>/dev/null; }

# 1. a clean stage: the staged flow runs under the constraint file by absolute
#    path; the resolved librelane is printed next to the pin; the record is written
reset
run_wrapper FAB_STUB_LIBRELANE="$pin"
[[ $RUN_RC -eq 0 ]] || fail "clean stage: expected exit 0, got $RUN_RC: $(cat "$work/stderr")"
grep -qx "UV_CONSTRAINT=$constraints" "$work/seen" \
  || fail "clean stage: the staged flow did not get UV_CONSTRAINT=$constraints: $(seen)"
grep -qx 'constraint file: present' "$work/seen" || fail "clean stage: the constraint file is not at the path handed to the staged flow: $(seen)"
grep -qx "=== librelane $pin (recorded $pin, flow/fabulous-constraints.txt) ===" "$work/stdout" \
  || fail "clean stage: stdout does not print the resolved librelane: $(cat "$work/stdout")"
[[ -f $record ]] || fail "clean stage: no record written"
# the record names the librelane the venv resolved, the recorded pin and
# where that pin lives, next to the other tool versions (issue #339)
[[ "$(python3 -c 'import json,sys; l=json.load(open(sys.argv[1]))["tools"]["librelane"]; print(l["resolved"], l["recorded_pin"], l["pin_file"])' "$record")" \
   == "$pin $pin flow/fabulous-constraints.txt" ]] \
  || fail "clean stage: the record does not name the resolved librelane and the recorded pin: $(cat "$record")"

# 2. a fab-venv kept from an earlier run whose librelane is off the record is
#    removed before the staged flow runs, which rebuilds it
reset; seed_venv 3.0.19
run_wrapper FAB_STUB_LIBRELANE="$pin"
[[ $RUN_RC -eq 0 ]] || fail "off-record venv: expected exit 0, got $RUN_RC: $(cat "$work/stderr")"
grep -qx 'venv: rebuilt' "$work/seen" || fail "off-record venv: the staged flow was handed the earlier run's venv: $(seen)"
grep -qx "=== librelane $pin (recorded $pin, flow/fabulous-constraints.txt) ===" "$work/stdout" \
  || fail "off-record venv: stdout does not print the resolved librelane: $(cat "$work/stdout")"
grep -q 'librelane 3.0.19' "$work/stdout" || fail "off-record venv: the wrapper does not say which librelane it dropped: $(cat "$work/stdout")"

# 3. a fab-venv on the record is left alone
reset; seed_venv "$pin"
run_wrapper FAB_STUB_LIBRELANE="$pin" FAB_STUB_KEEP_VENV=1
[[ $RUN_RC -eq 0 ]] || fail "on-record venv: expected exit 0, got $RUN_RC: $(cat "$work/stderr")"
grep -qx 'venv: reused' "$work/seen" || fail "on-record venv: the wrapper removed a venv that matches the record: $(seen)"

# 4. a failed staged run keeps its exit status, and the resolved librelane is
#    still printed (that is the line that explains a broken FABulous)
reset
run_wrapper FAB_STUB_LIBRELANE=3.1.0 FAB_STUB_RC=7
[[ $RUN_RC -eq 7 ]] || fail "failed staged run: expected the staged flow's exit 7, got $RUN_RC"
grep -qx "=== librelane 3.1.0 (recorded $pin, flow/fabulous-constraints.txt) ===" "$work/stdout" \
  || fail "failed staged run: stdout does not print the resolved librelane: $(cat "$work/stdout")"
[[ ! -e $record ]] || fail "failed staged run: record written"

# 5. a staged run that passed under another librelane writes no record
reset
run_wrapper FAB_STUB_LIBRELANE=3.1.0
[[ $RUN_RC -eq 1 ]] || fail "off-record result: expected exit 1, got $RUN_RC"
[[ ! -e $record ]] || fail "off-record result: record written"
if ! grep -q 'librelane 3.1.0' "$work/stderr" || ! grep -q "recorded $pin" "$work/stderr"; then
  fail "off-record result: stderr does not name both versions: $(cat "$work/stderr")"
fi

# 6. no constraint file, or one without the pin: blinky does NOT RUN (exit 2,
#    the prerequisite status), so the staged flow never runs unconstrained
reset; mv "$constraints" "$constraints.part"
run_wrapper FAB_STUB_LIBRELANE="$pin"
[[ $RUN_RC -eq 2 ]] || fail "missing constraint file: expected exit 2, got $RUN_RC"
[[ ! -e $work/seen ]] || fail "missing constraint file: the staged flow ran: $(seen)"
: > "$constraints"
run_wrapper FAB_STUB_LIBRELANE="$pin"
[[ $RUN_RC -eq 2 ]] || fail "constraint file without a pin: expected exit 2, got $RUN_RC"
[[ ! -e $work/seen ]] || fail "constraint file without a pin: the staged flow ran: $(seen)"
mv -f "$constraints.part" "$constraints"

echo "ok"
