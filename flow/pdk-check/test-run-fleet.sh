#!/usr/bin/env bash
# PDK-free, network-free regression test for flow/pdk-check/run-fleet.sh: the
# fleet harness must record each check's real exit status, read the smoke
# stage codes itself, run its diagnostics only for a failed check, and exit
# non-zero whenever a required check failed or was skipped (issue #62).
#
#   flow/pdk-check/test-run-fleet.sh
#
# The harness is copied into a scratch git checkout, because it derives the
# records directory and the scripts it runs from its own location. The five
# scripts under test, setup-pdk, abut-check and every tool (uvx, klt, yosys,
# openroad, apt-get, the tkinter probe) are stubs driven by the environment.
# shellcheck disable=SC2016,SC2034  # check() evals its argument; RC and the stub generators are read through it
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"
work="$(cd "$work" && pwd -P)"
trap 'rm -rf "$work"' EXIT
repo="$work/repo"                 # scratch checkout holding the harness
bin="$work/bin"                   # stub tools, first on PATH
real_python3="$(command -v python3)"
pin_rev=f6eeac7dad085ffcc829ccfd721f7b4ce39edcf7
all_passing="abutment-step,fabulous,run-lvs,run-par,smoke,synth"

fail() { echo "FAIL: $*" >&2; exit 1; }
check() { if eval "$1"; then echo "ok: $2"; else fail "$2 ($1)"; fi; }
# is <value> <expected> <what>
is() { if [[ "$1" == "$2" ]]; then echo "ok: $3"; else fail "$3 (got '$1', expected '$2')"; fi; }

# --- fixture checkout -----------------------------------------------------------
mkdir -p "$repo/flow/pdk-check" "$repo/flow/smoke/records" "$repo/flow/tile/records" \
  "$repo/flow/tile/netlist" "$repo/layout/records" "$repo/rtl/common/fabulous/.FABulous"
git init -q "$repo"
cp "$root/flow/pdk-check/run-fleet.sh" "$repo/flow/pdk-check/"
cp "$root/flow/pdk.json" "$root/flow/klt.sh" "$repo/flow/"
echo "FAB_PROJ_VERSION='2.2.0'" > "$repo/rtl/common/fabulous/.FABulous/.env"

# stub_script <path> <name> [body on stdin]: logs its argv, runs the body,
# exits STUB_EXIT_<NAME> (dashes in the name become underscores).
stub_script() {
  local path="$repo/$1" name="$2" var
  var="STUB_EXIT_${name//-/_}"
  var="${var^^}"
  { echo '#!/usr/bin/env bash'
    printf 'echo "stub %s $*" >> "$STUB_LOG"\n' "$name"
    cat
    printf 'exit "${%s:-0}"\n' "$var"; } > "$path"
  chmod +x "$path"
}
cat > "$repo/flow/setup-pdk.sh" <<'STUB'
#!/usr/bin/env bash
if [[ "${1:-}" == "--verify" ]]; then
  echo "stub setup-pdk --verify"
  exit "${STUB_PDK_RC:-0}"
fi
echo "stub setup-pdk install into $PDK_ROOT" >> "$STUB_LOG"
[[ "${STUB_PDK_RC:-0}" -eq 0 ]] || exit "$STUB_PDK_RC"
for v in gf180mcuA gf180mcuB gf180mcuC gf180mcuD; do
  mkdir -p "$PDK_ROOT/$v"
  echo "open_pdks f6eeac7dad085ffcc829ccfd721f7b4ce39edcf7" > "$PDK_ROOT/$v/SOURCES"
done
STUB
chmod +x "$repo/flow/setup-pdk.sh"
stub_script layout/run-par.sh run-par < /dev/null
stub_script layout/run-lvs.sh run-lvs < /dev/null
stub_script flow/tile/run-synth.sh run-synth <<'STUB'
if [[ "${1:-}" == "--check" ]]; then exit "${STUB_EXIT_RUN_SYNTH_CHECK:-0}"; fi
STUB
stub_script flow/smoke/run-smoke.sh smoke <<'STUB'
echo
for lib in mcu7t5v0 mcu9t5v0; do
  for cmd in synthesize place-and-route; do
    [[ "$lib $cmd" == "${STUB_SMOKE_SKIP_STAGE:-}" ]] && continue
    st=0
    [[ "$lib $cmd" == "${STUB_SMOKE_FAIL_STAGE:-}" ]] && st=${STUB_SMOKE_STATUS:-7}
    echo "$lib $cmd exit=$st"
  done
done
echo "clean: 0 leak(s) in 4 file(s)"
STUB
stub_script flow/tile/run-fabulous.sh fabulous <<'STUB'
if [[ "${STUB_TKINTER_MISSING:-0}" -eq 1 && ! -e "$STUB_STATE/tk-installed" ]]; then
  echo "run-fabulous: generator failed (FABulous 2.2.0)" >&2
  exit 1
fi
echo "# fresh record" > flow/tile/records/fabulous-gen.txt
echo "clean: 0 leak(s) in 1 file(s)"
STUB
cat > "$repo/layout/abut-check.py" <<'STUB'
import json
import os
import sys

ok = os.environ.get("STUB_ABUT_FAIL") != "1"
seam = {"exit": 0 if ok else 1, "result": {"status": "pass" if ok else "fail"}}
print(json.dumps({"tile_gds": sys.argv[1], "seams": {"ns": seam, "ew": dict(seam)}}, indent=2))
STUB
cat > "$repo/layout/records/lvs.json" <<'STUB'
{"provenance": {"klt_version": "0.9.0"}}
STUB
# the record the passing abutment stub reproduces byte for byte
printf '{\n  "tile_gds": "layout/logic_tile_routed.gds",\n  "seams": {\n    "ns": {\n      "exit": 0,\n      "result": {\n        "status": "pass"\n      }\n    },\n    "ew": {\n      "exit": 0,\n      "result": {\n        "status": "pass"\n      }\n    }\n  }\n}\n' > "$repo/layout/records/abutment.json"
echo "# committed record" > "$repo/flow/tile/records/fabulous-gen.txt"
echo '{}' > "$repo/flow/smoke/records/mcu7t5v0.synth.json"
echo "// committed" > "$repo/flow/tile/netlist/logic_tile_routed_synth.v"
git -C "$repo" add -A
git -C "$repo" -c user.name=t -c user.email=t@t commit -qm fixture

# --- stub tools -------------------------------------------------------------------
mkdir -p "$bin"
cat > "$bin/uvx" <<'STUB'
#!/usr/bin/env bash
set -u
echo "uvx $*" >> "$STUB_LOG"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --quiet) shift ;;
    --from|--with) shift 2 ;;
    *) break ;;
  esac
done
exec "$@"
STUB
cat > "$bin/klt" <<'STUB'
#!/usr/bin/env bash
case "${1:-}" in
  --version) echo "klt 0.9.2" ;;
  lvs) echo "report: layout/records/lvs.json"; echo "status: match" ;;
  *) echo "klt-stub: unexpected argv: $*" >&2; exit 2 ;;
esac
STUB
cat > "$bin/FABulous" <<'STUB'
#!/usr/bin/env bash
if [[ "${STUB_TKINTER_MISSING:-0}" -eq 1 && ! -e "$STUB_STATE/tk-installed" ]]; then
  echo "ModuleNotFoundError: No module named 'tkinter'"
  exit 1
fi
echo "FABulous stub: generated"
STUB
cat > "$bin/apt-get" <<'STUB'
#!/usr/bin/env bash
echo "apt-get $*" >> "$STUB_LOG"
[[ "${STUB_APT_RC:-0}" -eq 0 ]] || exit "$STUB_APT_RC"
touch "$STUB_STATE/tk-installed"
STUB
cat > "$bin/python3" <<STUB
#!/usr/bin/env bash
if [[ "\${1:-}" == "-c" && "\${2:-}" == "import tkinter" ]]; then
  if [[ "\${STUB_TKINTER_MISSING:-0}" -eq 1 && ! -e "\$STUB_STATE/tk-installed" ]]; then
    echo "ModuleNotFoundError: No module named 'tkinter'" >&2
    exit 1
  fi
  exit 0
fi
exec "$real_python3" "\$@"
STUB
for t in yosys openroad uv; do
  printf '#!/usr/bin/env bash\necho "%s stub-version   "\n' "$t" > "$bin/$t"
done
chmod +x "$bin"/*
ln -s "$real_python3" "$bin/python"

# --- the harness under test --------------------------------------------------------
run_harness() {
  local eda_job="$1"; shift
  RC=0
  ( cd "$repo" && env PATH="$bin:$PATH" EDA_JOB_DIR="$eda_job" \
      PDK_ROOT="$work/incoming-pdk" PDK_CHECKS_PDK_ROOT="$work/pdk-root" \
      "$@" bash flow/pdk-check/run-fleet.sh ) \
    > "$work/harness.out" 2> "$work/harness.err" || RC=$?
}
# run_case <EDA_JOB_DIR> [VAR=value ...]: a fresh checkout, then the harness.
run_case() {
  export STUB_LOG="$work/stub.log" STUB_STATE="$work/state"
  rm -rf "$STUB_LOG" "$STUB_STATE" "$repo/flow/pdk-check/records" "$repo/layout/.klt"
  mkdir -p "$STUB_STATE"
  git -C "$repo" checkout -q -- .
  run_harness "$@"
  REC="$repo/flow/pdk-check/records/$(ls "$repo/flow/pdk-check/records")"
}
# j <jq filter>: one line of results.json
j() { jq -r "$1" "$REC/results.json"; }
exit_of() { j ".checks[] | select(.name==\"$1\") | .exit_code"; }
kind_of() { j ".checks[] | select(.name==\"$1\") | .kind"; }

# 1. Everything passes: exit 0, six required checks, no diagnostic, and the
#    records directory is the job's group.
job_dir=/var/tmp/eda-job-rs-20261207T004245Z-ba01605b-s00
run_case "$job_dir"
check '[ "$RC" -eq 0 ]' "all-pass exits 0"
is "$(basename "$REC")" rs-20261207T004245Z-ba01605b "records dir is the job group"
is "$(j .verdict.ok)" true "verdict.ok"
is "$(j '.verdict.passed | sort | join(",")')" "$all_passing" "six required checks passed"
is "$(j .verdict.diagnostics)" '{}' "no diagnostic on a clean run"
is "$(exit_of run-synth-check)" 0 "run-synth --check is recorded"
is "$(kind_of run-synth-check)" informational "run-synth --check is informational"
is "$(j '.checks[] | select(.name=="smoke") | .stages | [.[]] | map(tostring) | join(",")')" 0,0,0,0 "four smoke stage codes read across a blank log line"
is "$(j .abutment_record)" "identical to layout/records/abutment.json" "abutment record compared with the committed one"
is "$(j .tkinter.action)" none "no apt step when tkinter imports"
is "$(j .pdk.harness_pdk_root)" "$work/incoming-pdk" "incoming PDK_ROOT recorded"
is "$(j .pdk.root)" "$work/pdk-root" "the run-local PDK root is recorded"
is "$(j .pdk.root_source)" explicit "the root is exported, so every consumer verifies it"
is "$(j .pdk.variants.gf180mcuC)" "open_pdks $pin_rev" "PDK variants read from the installed store"
check '! grep -q apt-get "$STUB_LOG"' "apt-get not called"
check '[ -s "$REC/tree.patch" ]' "tree.patch records what the run rewrote"
check 'grep -q "^ M flow/tile/records/fabulous-gen.txt$" "$REC/tree-status.txt"' "tree-status lists the rewritten record"
check '[ -f "$REC/regenerated/flow/tile/records/fabulous-gen.txt" ]' "regenerated record copied"
check 'grep -q "fresh record" "$REC/regenerated/flow/tile/records/fabulous-gen.txt"' "regenerated record is the run's, not the committed one"
check '! ls "$REC/regenerated/flow/smoke/records/mcu7t5v0.synth.json" >/dev/null 2>&1' "a record the run left alone is not collected as regenerated"
check 'grep -q "^+++ b/flow/tile/records/fabulous-gen.txt$" "$REC/tree.patch"' "tree.patch carries the rewrite"
check 'jq -e ".seams.ns.result.status == \"pass\"" "$REC/abutment.json" >/dev/null' "abutment.json collected"
is "$(tail -n 1 "$REC/logs/run-par.txt")" '$ layout/run-par.sh --check' "check log names the command that ran"
is "$(j '.checks[] | select(.name=="run-par") | .command')" "layout/run-par.sh --check" "command recorded without padding"
is "$(j '.checks[] | select(.name=="pdk") | .command')" "flow/setup-pdk.sh" "a bare command is recorded without padding"
is "$(j '.tools.openroad')" "openroad stub-version" "version strings are trimmed"
check 'grep -q "^stub run-par --check$" "$STUB_LOG"' "run-par ran with --check"
check 'grep -q "^stub fabulous $" "$STUB_LOG"' "run-fabulous ran as the issue lists it (no --check mode)"
check '! ls "$REC"/.facts.json "$REC"/.table.tsv >/dev/null 2>&1' "scratch files removed"

# Retry the same group in place while the first run's passing evidence exists.
git -C "$repo" restore flow/tile/records/fabulous-gen.txt
cp -R "$REC" "$work/first-records"
cp "$STUB_LOG" "$work/first-stub.log"
run_harness "$job_dir" STUB_SMOKE_SKIP_STAGE="mcu9t5v0 place-and-route"
is "$RC" 2 "an existing records directory refuses a retry"
check 'diff -r "$work/first-records" "$REC"' "retry preserves the first run's logs and artifacts"
check 'cmp "$work/first-stub.log" "$STUB_LOG"' "retry stops before running a check"

# A fresh group must refuse each kind of pre-existing input independently.
dirty_job=/var/tmp/eda-job-dirty-s00
echo '# local edit' >> "$repo/flow/klt.sh"
run_harness "$dirty_job"
is "$RC" 2 "a tracked edit refuses a fresh group"
check 'grep -Fq "flow/klt.sh" "$work/harness.err"' "the refusal identifies the tracked edit"
git -C "$repo" add flow/klt.sh
run_harness "$dirty_job"
is "$RC" 2 "a staged edit also refuses a fresh group"
git -C "$repo" restore --staged --worktree flow/klt.sh
echo 'local backup' > "$repo/flow/pdk.json.bak"
git -C "$repo" config status.showUntrackedFiles no
run_harness "$dirty_job"
is "$RC" 2 "an untracked file refuses a fresh group even when hidden by git config"
check 'grep -Fq "flow/pdk.json.bak" "$work/harness.err"' "the refusal identifies the untracked file"
check '[ ! -e "$repo/flow/pdk-check/records/dirty" ]' "a dirty checkout creates no group records"
check 'cmp "$work/first-stub.log" "$STUB_LOG"' "checkout validation runs before any tools"
git -C "$repo" config --unset status.showUntrackedFiles
rm "$repo/flow/pdk.json.bak"

# 2. run-lvs --check exits 3: the job exits 1 and the recheck runs under the
#    klt version the record names; no other diagnostic.
run_case "" STUB_EXIT_RUN_LVS=3
check '[ "$RC" -eq 1 ]' "a failed check exits 1"
is "$(j '.verdict.failed | join(",")')" run-lvs "run-lvs reported failed"
is "$(exit_of run-lvs)" 3 "real exit status recorded"
is "$(j '.verdict.diagnostics["run-lvs-recheck"]')" 0 "run-lvs-recheck ran"
is "$(kind_of run-lvs-recheck)" diagnostic "recheck is a diagnostic"
check 'grep -q "^uvx --quiet --from klayout-tools==0.9.0 --with klayout==0.30.12 klt lvs --check layout/records/lvs.json$" "$STUB_LOG"' "recheck under the record's klt version"
check 'grep -q "^## klt 0.9.0 " "$REC/logs/run-lvs-recheck.txt"' "recheck log says which version and why"
check 'grep -q "^status: match$" "$REC/logs/run-lvs-recheck.txt"' "recheck log keeps klt's verdict"
check '! grep -q FABulous "$STUB_LOG"' "no fabulous diagnostic"

# 3. A smoke stage fails while the script exits 0: the stage code is read.
run_case "" STUB_SMOKE_FAIL_STAGE="mcu9t5v0 place-and-route"
check '[ "$RC" -eq 1 ]' "a failed smoke stage exits 1"
is "$(j '.verdict.failed | join(",")')" smoke "smoke reported failed from its stage code"
is "$(exit_of smoke)" 0 "the script's own status is recorded as it was"

run_case "" STUB_SMOKE_SKIP_STAGE="mcu9t5v0 place-and-route"
is "$RC" 1 "missing smoke stage exits 1"
is "$(j '.verdict.failed | join(",")')" smoke "missing stage evidence fails smoke"

run_case "" STUB_SMOKE_FAIL_STAGE="mcu9t5v0 place-and-route" STUB_SMOKE_STATUS=unknown
is "$RC" 1 "invalid smoke status exits 1"
is "$(j '.verdict.failed | join(",")')" smoke "invalid stage evidence fails smoke"
is "$(j '.checks[] | select(.name=="smoke") | .stages | length')" 3 "only valid smoke stage codes are recorded"

# 4. tkinter is missing and apt installs it: the step is recorded, FABulous runs.
run_case "" STUB_TKINTER_MISSING=1
check '[ "$RC" -eq 0 ]' "tkinter installed in-job: exit 0"
is "$(j '.tkinter | [.before, .action, .after] | join(" | ")')" \
  "ModuleNotFoundError | apt-get install --no-install-recommends python3-tk | import ok" "tkinter before, action and after recorded"
is "$(kind_of python3-tk-install)" setup "the apt step is a setup step"
check 'grep -q "apt-get install -y --no-install-recommends python3-tk" "$STUB_LOG"' "the documented prerequisite is what gets installed"

# 5. tkinter is missing and apt fails: FABulous fails and its diagnostic keeps
#    the generator's output.
run_case "" STUB_TKINTER_MISSING=1 STUB_APT_RC=100
check '[ "$RC" -eq 1 ]' "apt failure: exit 1"
is "$(j '.verdict.failed | join(",")')" fabulous "fabulous reported failed"
is "$(j '.verdict.setup_failed | join(",")')" python3-tk-install "the failed apt step is reported"
is "$(j '.verdict.diagnostics["fabulous-diagnostic"]')" 1 "diagnostic records the generator's exit code"
check 'grep -q "ModuleNotFoundError" "$REC/logs/fabulous-diagnostic.txt"' "diagnostic keeps the generator's error"

# 6. The PDK setup fails: the PDK-dependent checks are skipped, not run, and
#    the abutment step still runs (it needs no PDK).
partial="$work/partial-pdk"
mkdir -p "$partial/gf180mcuC"
: > "$partial/gf180mcuC/SOURCES"
run_case "" STUB_PDK_RC=2 PDK_CHECKS_PDK_ROOT="$partial"
check '[ "$RC" -eq 1 ]' "PDK setup failure: exit 1"
is "$(j '.pdk.variants | has("gf180mcuC") and .gf180mcuC == null')" true "an empty SOURCES file records a null revision"
is "$(j '.verdict.skipped | sort | join(",")')" "fabulous,run-lvs,run-par,smoke,synth" "PDK-dependent checks skipped"
is "$(j '.verdict.setup_failed | sort | join(",")')" "pdk,pdk-verify" "setup failures reported"
is "$(j '.verdict.passed | join(",")')" abutment-step "abutment-step still ran"
check '! grep -q "stub run-par" "$STUB_LOG"' "run-par was not run"

# 7. A seam fails: the abutment step is a failed required check even though
#    the interpreter exited 0.
run_case "" STUB_ABUT_FAIL=1
check '[ "$RC" -eq 1 ]' "failing seam: exit 1"
is "$(j '.verdict.failed | join(",")')" abutment-step "abutment-step reported failed"
is "$(j .abutment_record)" "differs from layout/records/abutment.json (logs/abutment-diff.txt)" "abutment record compared with the committed one"
check '[ -s "$REC/logs/abutment-diff.txt" ]' "the seam diff is kept"

# 8. An informational failure (the committed netlist is stale under this
#    host's yosys) is reported but does not fail the job.
run_case "" STUB_EXIT_RUN_SYNTH_CHECK=3
check '[ "$RC" -eq 0 ]' "a stale committed netlist does not fail the job"
is "$(exit_of run-synth-check)" 3 "run-synth --check exit 3 recorded"
is "$(exit_of synth)" 0 "run-synth is a separate run"
is "$(j .verdict.ok)" true "verdict.ok with an informational failure"

# 9. Without the harness the records directory is cut from the time and the
#    source commit, and the fallback name is what the run wrote into.
is "$(basename "$REC" | cut -c1-3)" rs- "local run still gets an rs- records dir"
is "$(basename "$REC" | rev | cut -c1-8 | rev)" "$(git -C "$repo" rev-parse HEAD | cut -c1-8)" "local records dir carries the HEAD commit"

# A local change to an older record can coexist with a new group's evidence.
git -C "$repo" restore flow/tile/records/fabulous-gen.txt
git -C "$repo" add "$REC/tree-status.txt"
echo "local annotation" >> "$REC/tree-status.txt"
run_harness /var/tmp/eda-job-next-s00
is "$RC" 0 "a fresh group can run alongside edited records"
check '! grep -Fq "local annotation" "$repo/flow/pdk-check/records/next/tree.patch"' "the patch excludes edits to older records"

echo "PASS: test-run-fleet.sh"
