#!/usr/bin/env bash
# flow/pdk-check/run-fleet.sh — the PDK-dependent checks of this repository,
# run on one host and recorded (issue #62; operator ruling 2026-12-06: as a
# repo-script job on the batch fleet's heavy image).
#
#   flow/pdk-check/run-fleet.sh
#
# The heavy image (2AMLogic/2am infra/aws/repo-script-submit.py
# --image-profile heavy --wait-for-capacity 600) carries yosys, OpenROAD and
# jq; the job venv (requirements-fleet.txt) carries uv and ciel, which the
# image lacks. The same script runs unchanged on a worker that has them.
#
# The PDK is installed by this repository's own installer, flow/setup-pdk.sh,
# into a run-local root outside the checkout: the image bakes no PDK, and the
# root every consumer verifies (flow/pdk-root.sh) must carry all four gf180mcu
# variants. The image's own klt is never used; flow/klt.sh resolves the pin
# from flow/pdk.json.
#
# What runs, in this order (a failed check does not stop the rest):
#   pdk, pdk-verify     flow/setup-pdk.sh, then --verify
#   run-par             layout/run-par.sh --check
#   run-lvs             layout/run-lvs.sh --check
#   run-synth-check     flow/tile/run-synth.sh --check (informational)
#   smoke               flow/smoke/run-smoke.sh (the four stage exit codes
#                       are read from its log as well as its own)
#   synth               flow/tile/run-synth.sh
#   python3-tk-install  only when `python3 -c 'import tkinter'` fails:
#                       FABulous 2.2.0 imports tkinter at module load and the
#                       heavy image ships none (the step CI's blinky job takes)
#   fabulous            flow/tile/run-fabulous.sh
#   abutment-step       the step after place-and-route in layout/run-par.sh,
#                       which --check never reaches: the python and klt of
#                       klt_bin_dir(), on the committed routed GDS
# then one diagnostic per failed check (run-lvs-recheck under the klt version
# the record names, fabulous-diagnostic with the generator's output kept).
#
# The checks that hash committed records run before any script regenerates a
# record in the checkout, so a rewrite by this run cannot look like drift.
# When the PDK setup fails the PDK-dependent checks are not run: each would
# only repeat setup-pdk's exit 2.
#
# Everything lands in flow/pdk-check/records/<job>/ (logs/, results.json,
# tree.patch = what the run rewrote in the checkout). Exit 0 only when every
# required check passed.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(git -C "$here" rev-parse --show-toplevel)" || exit 2
cd "$root" || exit 2

# Records directory. Under the batch harness EDA_JOB_DIR is
# /var/tmp/eda-job-<job id>, and a job id is <group>-sNN; elsewhere the name
# is cut from the time and the source commit, so every run gets its own.
group=""
if [[ "${EDA_JOB_DIR:-}" == */eda-job-* ]]; then
  job="${EDA_JOB_DIR##*/eda-job-}"
  group="${job%-s[0-9][0-9]}"
fi
if [[ -z "$group" ]]; then
  commit8="$(git rev-parse HEAD)"
  commit8="${RS_COMMIT:-$commit8}"
  group="rs-$(date -u +%Y%m%dT%H%M%SZ)-${commit8:0:8}"
fi
records="flow/pdk-check/records"
source_paths=(. ":(exclude)$records")
# The final status and patch attribute every change in these paths to this run.
starting_status=$(git status --porcelain=v1 -uall --ignore-submodules=none -- "${source_paths[@]}") || exit 2
if [[ -n "$starting_status" ]]; then
  echo "run-fleet: a clean checkout is required outside $records" >&2
  printf '%s\n' "$starting_status" >&2
  exit 2
fi
rec="$records/$group"
rec_abs="$root/$rec"
mkdir -p "$records" || exit 2
# Claim the group atomically before writing evidence or running any checks.
mkdir "$rec" || exit 2
mkdir "$rec/logs" || exit 2
table="$rec/.table.tsv"
: > "$table"
started="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
export rec_abs

# run <name> <kind> <seconds> <command...>
#   kind: setup | required | informational | diagnostic
#   The command runs under `timeout`, its output is appended to
#   logs/<name>.txt, and one row (name, kind, exit, wall seconds, command)
#   is appended to the results table. Returns the command's exit status.
run() {
  local name="$1" kind="$2" lim="$3" st s0 cmd
  shift 3
  cmd="$(printf '%q ' "$@")"
  cmd="${cmd% }"
  { echo "# $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "cwd: $PWD"
    echo "\$ $cmd"; } >> "$rec/logs/$name.txt"
  s0=$(date +%s)
  timeout --kill-after=60 "$lim" "$@" >> "$rec/logs/$name.txt" 2>&1
  st=$?
  printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$kind" "$st" "$(( $(date +%s) - s0 ))" "$cmd" >> "$table"
  echo "run-fleet: $name exit=$st"
  return "$st"
}

first() { "$@" 2>&1 | head -n 1 | sed 's/[[:space:]]*$//'; }
tk_probe() { python3 -c 'import tkinter' >/dev/null 2>&1; }

# --- environment: the pin, the tools it resolves to, the image ----------------
host_klt="$(type -P klt || true)"
host_klt_version=""
[[ -z "$host_klt" ]] || host_klt_version="$(first "$host_klt" --version)"
# shellcheck disable=SC1091  # sourced by design: flow/klt.sh defines klt() and klt_bin_dir()
source "$root/flow/klt.sh" || exit 2
klt_bin="$(klt_bin_dir)" || exit 2
tk_before="import ok"
tk_probe || tk_before="ModuleNotFoundError"

if [[ -f /etc/eda-batch-image.json ]]; then
  cp /etc/eda-batch-image.json "$rec/image.json"
fi

# --- PDK: this repository's installer, into a run-local root -------------------
harness_pdk_root="${PDK_ROOT:-}"
pdk_root="${PDK_CHECKS_PDK_ROOT:-${EDA_JOB_DIR:-/var/tmp/pdk-check}/pdk-root}"
export PDK_ROOT="$pdk_root"
pdk_rc=0
run pdk setup 1500 flow/setup-pdk.sh || pdk_rc=$?
run pdk-verify setup 300 flow/setup-pdk.sh --verify || pdk_rc=$?

# --- the checks -----------------------------------------------------------------
rc_lvs="" rc_fab=""
if [[ $pdk_rc -eq 0 ]]; then
  run run-par required 600 layout/run-par.sh --check
  run run-lvs required 600 layout/run-lvs.sh --check; rc_lvs=$?
  run run-synth-check informational 900 flow/tile/run-synth.sh --check
  run smoke required 1800 flow/smoke/run-smoke.sh
  run synth required 900 flow/tile/run-synth.sh
  tk_action="none"
  if ! tk_probe; then
    tk_action="apt-get install --no-install-recommends python3-tk"
    run python3-tk-install setup 900 bash -c \
      'apt-get update -qq && apt-get install -y --no-install-recommends python3-tk'
  fi
  tk_after="import ok"
  tk_probe || tk_after="ModuleNotFoundError"
  run fabulous required 900 flow/tile/run-fabulous.sh; rc_fab=$?
else
  tk_action=none; tk_after="$tk_before"
  echo "run-fleet: PDK setup failed (exit $pdk_rc); the PDK-dependent checks were not run" >&2
fi

# abutment-step: lines 52-53 of layout/run-par.sh, on the committed routed GDS.
step_abutment() {
  local kbin
  # shellcheck disable=SC1091  # sourced by design, as layout/run-par.sh does
  source flow/klt.sh || return 2
  kbin="$(klt_bin_dir)" || return 2
  echo "klt_bin_dir: $kbin"
  echo "klt resolved on PATH for this step: $(PATH="$kbin:$PATH" type -P klt)"
  PATH="$kbin:$PATH" "$kbin/python" -I -c 'import sys; print("python:", sys.executable)'
  PATH="$kbin:$PATH" "$kbin/python" -I layout/abut-check.py layout/logic_tile_routed.gds \
    layout/.klt/abut > "$rec_abs/abutment.json" || return $?
  jq -e '(.seams | length) == 2 and all(.seams[]; .exit == 0 and .result.status == "pass")' \
    "$rec_abs/abutment.json" >/dev/null
}
export -f step_abutment
run abutment-step required 600 bash -c step_abutment

abut_diff="no record written"
if [[ -s "$rec/abutment.json" ]]; then
  if diff -u layout/records/abutment.json "$rec/abutment.json" > "$rec/logs/abutment-diff.txt"; then
    abut_diff="identical to layout/records/abutment.json"
  else
    abut_diff="differs from layout/records/abutment.json (logs/abutment-diff.txt)"
  fi
fi

# --- diagnostics, one per failed check ------------------------------------------
if [[ -n "$rc_lvs" && $rc_lvs -ne 0 ]]; then
  rec_ver="$(jq -r '.provenance.klt_version // empty' layout/records/lvs.json 2>/dev/null)"
  if [[ -n "$rec_ver" ]]; then
    echo "## klt $rec_ver is the version layout/records/lvs.json was recorded with; the pin is $KLT_SPEC" \
      > "$rec/logs/run-lvs-recheck.txt"
    run run-lvs-recheck diagnostic 600 uvx --quiet --from "klayout-tools==$rec_ver" \
      --with "$KLAYOUT_SPEC" klt lvs --check layout/records/lvs.json
  fi
fi

step_fabulous_diagnostic() {
  local ver scratch generator_rc
  tk_probe && echo "tkinter: import ok" || echo "tkinter: import fails"
  ver="$(sed -n "s/^FAB_PROJ_VERSION='\(.*\)'/\1/p" rtl/common/fabulous/.FABulous/.env)"
  scratch="$(mktemp -d)" || return 3
  cp -r rtl/common/fabulous "$scratch/proj" || return 3
  ( cd "$scratch/proj" && env PYTHONHASHSEED=0 uvx --from "FABulous-FPGA==$ver" FABulous \
      --log "$scratch/gen.log" script FABulous.tcl ) 2>&1 | tail -n 60
  generator_rc=${PIPESTATUS[0]}
  rm -rf "$scratch"
  return "$generator_rc"
}
export -f step_fabulous_diagnostic tk_probe
if [[ -n "$rc_fab" && $rc_fab -ne 0 ]]; then
  run fabulous-diagnostic diagnostic 900 bash -c step_fabulous_diagnostic
fi

# --- what the run rewrote in the checkout ---------------------------------------
git status --porcelain=v1 -uall --ignore-submodules=none -- "${source_paths[@]}" > "$rec/tree-status.txt" || exit 2
git diff -- "${source_paths[@]}" > "$rec/tree.patch" || exit 2
# every file the run rewrote, copied at its checkout path
while IFS= read -r line; do
  f="${line:3}"
  [[ "$line" != *" -> "* && -f "$f" ]] || continue
  mkdir -p "$rec/regenerated/$(dirname "$f")"
  cp "$f" "$rec/regenerated/$f"
done < "$rec/tree-status.txt"

# --- results.json ----------------------------------------------------------------
fab_pin="$(sed -n "s/^FAB_PROJ_VERSION='\(.*\)'/\1/p" rtl/common/fabulous/.FABulous/.env)"
jq -n \
  --arg group "$group" --arg started "$started" --arg finished "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --arg commit "${RS_COMMIT:-}" --arg src_sha256 "${RS_SRC_SHA256:-}" \
  --arg synthetic_head "${RS_SYNTHETIC_HEAD:-0}" \
  --arg head "$(git rev-parse HEAD)" \
  --arg harness_pdk_root "$harness_pdk_root" --arg pdk_root "$pdk_root" \
  --argjson pdk_rc "$pdk_rc" \
  --arg sim_backend "${KLT_SIM_BACKEND:-}" \
  --arg klt_spec "$KLT_SPEC" --arg klayout_spec "$KLAYOUT_SPEC" \
  --arg klt "$(first klt --version)" --arg klt_bin_dir "$klt_bin" \
  --arg klt_bin_klt "$(first "$klt_bin/klt" --version)" \
  --arg klt_python "$(first "$klt_bin/python" --version)" \
  --arg host_klt "${host_klt:-not on PATH}" --arg host_klt_version "$host_klt_version" \
  --arg yosys "$(first yosys -V)" --arg openroad "$(first openroad -version)" \
  --arg uv "$(first uv --version)" --arg python3 "$(first python3 --version)" \
  --arg jq "$(first jq --version)" --arg git "$(first git --version)" \
  --arg ciel_pin "$(jq -er .installer.version flow/pdk.json)" \
  --arg open_pdks_pin "$(jq -er .open_pdks_revision flow/pdk.json)" \
  --arg fabulous_pin "$fab_pin" \
  --arg tk_before "$tk_before" --arg tk_after "$tk_after" --arg tk_action "$tk_action" \
  --arg abut_diff "$abut_diff" \
  '{group: $group, started_at: $started, finished_at: $finished,
    commit: $commit, source_tarball_sha256: $src_sha256,
    synthetic_head: ($synthetic_head == "1"), head: $head,
    harness_pdk_root: $harness_pdk_root, pdk_root: $pdk_root, pdk_exit_code: $pdk_rc,
    klt_sim_backend: $sim_backend, abutment_record: $abut_diff,
    tools: {klt_spec: $klt_spec, klt: $klt, klt_bin_dir: $klt_bin_dir,
      klt_bin_klt: $klt_bin_klt, klt_python: $klt_python,
      host_klt: $host_klt, host_klt_version: $host_klt_version,
      klayout_spec: $klayout_spec, yosys: $yosys, openroad: $openroad, uv: $uv,
      python3: $python3, jq: $jq, git: $git, ciel_pin: $ciel_pin,
      open_pdks_pin: $open_pdks_pin, fabulous_pin: $fabulous_pin},
    tkinter: {before: $tk_before, action: $tk_action, after: $tk_after}}' \
  > "$rec/.facts.json" || exit 2

python3 - "$rec" <<'PY' || exit 2
import json
import re
import sys
from pathlib import Path

rec = Path(sys.argv[1])
facts = json.loads((rec / ".facts.json").read_text())
checks = []
for line in (rec / ".table.tsv").read_text().splitlines():
    name, kind, code, wall, command = line.split("\t", 4)
    checks.append({"name": name, "kind": kind, "exit_code": int(code),
                   "wall_seconds": int(wall), "command": command,
                   "log": f"logs/{name}.txt"})
by_name = {c["name"]: c for c in checks}

stages = {}
smoke_log = rec / "logs" / "smoke.txt"
if smoke_log.is_file():
    stage_row = re.compile(r"(mcu7t5v0|mcu9t5v0)\s+(synthesize|place-and-route)\s+exit=([0-9]{1,3})")
    for line in smoke_log.read_text().splitlines():
        match = stage_row.fullmatch(line.strip())
        if match:
            lib, cmd, status = match.groups()
            code = int(status)
            if code <= 255:
                stages[f"{lib} {cmd}"] = code
if "smoke" in by_name:
    by_name["smoke"]["stages"] = stages

pin = json.loads(Path("flow/pdk.json").read_text())
pdk_root = Path(facts["pdk_root"])
variants = {}
for variant in pin["variants"]:
    sources = pdk_root / variant / "SOURCES"
    variants[variant] = None
    if sources.is_file():
        with sources.open() as stream:
            variants[variant] = stream.readline().strip() or None
pdk = {"root": facts.pop("pdk_root"), "harness_pdk_root": facts.pop("harness_pdk_root"),
       "root_source": "explicit", "installer": "flow/setup-pdk.sh",
       "open_pdks_revision": pin["open_pdks_revision"], "variants": variants}
facts.pop("pdk_exit_code")

expected = ["run-par", "run-lvs", "smoke", "synth", "fabulous", "abutment-step"]
skipped = [name for name in expected if name not in by_name]
failed = []
for check in checks:
    if check["kind"] != "required":
        continue
    bad = check["exit_code"] != 0
    if check["name"] == "smoke":
        bad = bad or len(stages) != 4 or any(stages.values())
    if bad:
        failed.append(check["name"])
passed = [c["name"] for c in checks if c["kind"] == "required" and c["name"] not in failed]
setup_failed = [c["name"] for c in checks if c["kind"] == "setup" and c["exit_code"] != 0]

manifest = rec / "image.json"
if manifest.is_file():
    facts["image_manifest"] = json.loads(manifest.read_text())
run = {"schema": "gf180-fpga.pdk-check/1", "job": facts, "pdk": pdk, "checks": checks,
       "started_at": facts.pop("started_at"), "finished_at": facts.pop("finished_at"),
       "abutment_record": facts.pop("abutment_record")}
for key in ("tools", "tkinter"):
    run[key] = facts.pop(key)
run["verdict"] = {"passed": passed, "failed": failed, "skipped": skipped,
                   "setup_failed": setup_failed,
                   "informational": {c["name"]: c["exit_code"] for c in checks if c["kind"] == "informational"},
                   "diagnostics": {c["name"]: c["exit_code"] for c in checks if c["kind"] == "diagnostic"},
                   "ok": not (failed or skipped or setup_failed)}
(rec / "results.json").write_text(json.dumps(run, indent=2) + "\n")
(rec / ".facts.json").unlink()
(rec / ".table.tsv").unlink()
PY
rc=$?
[[ $rc -eq 0 ]] || exit 2
jq -c '.verdict' "$rec/results.json"
echo "run-fleet: records in $rec"
jq -e '.verdict.ok' "$rec/results.json" >/dev/null
