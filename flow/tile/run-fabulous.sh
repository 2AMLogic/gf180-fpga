#!/usr/bin/env bash
# Record a FABulous generator run on the vendored description (ADR-0001's
# deferred question: does the pinned FABulous generate a gf180mcu fabric with
# no change to rtl/common/fabulous/?). Runs FABulous 2.2.0 (the version in
# rtl/common/fabulous/.FABulous/.env) through uvx on a scratch copy, so the
# vendored tree is never written; fails if the run changes any vendored file.
#
#   flow/tile/run-fabulous.sh    writes flow/tile/records/fabulous-gen.txt
#
# The generator runs under a pinned PYTHONHASHSEED (the caller's value is
# overridden): FABulous builds its tile list from a set, so without the pin
# the tile order in the log changes with every run (issue #201).
#
# The generator's stdout and stderr are captured in the scratch directory. On
# a failure its own exit status and the tail of that output go to stderr
# before the wrapper exits 1, so a caller that keeps the wrapper's output
# (the fleet harness: logs/fabulous.txt) holds the original failure without
# a second run outside this guard (issue #315). On success they are
# discarded; the record is written from the generator's own log.
#
# FABulous's own dependencies are pinned too (issue #336): `uvx --from`
# resolves them to whatever is newest on PyPI, and librelane 3.1.0 dropped a
# module FABulous 2.2.0 imports. flow/fabulous-constraints.txt is handed to
# both uvx calls as uv's constraint file, by absolute path because the
# generator runs from a scratch directory. The librelane the environment
# resolved is read back before the run, so it reaches this wrapper's stderr
# even when the generator fails, next to the recorded pin. An environment
# known to be off the record does not run the generator; a run whose librelane
# is not the recorded one writes no record. A record that is written carries
# both in its header (issue #339), so the committed evidence names the
# dependency set that produced it after the log line is gone.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$here/../klt.sh" || exit 2
src="$here/../../rtl/common/fabulous"
ver="$(sed -n "s/^FAB_PROJ_VERSION='\(.*\)'/\1/p" "$src/.FABulous/.env")"
constraints="$(cd "$here/.." && pwd)/fabulous-constraints.txt"
librelane_pin="$(sed -n 's/^librelane==//p' "$constraints" 2>/dev/null)"
if [[ -z "$librelane_pin" ]]; then
  echo "run-fabulous: $constraints must exist and record one librelane==<version> pin (issue #336)" >&2
  exit 3
fi
# The probe and the generator are the same `--from` request under the same
# constraint, so uv hands both one environment.
librelane="$(env UV_CONSTRAINT="$constraints" uvx --quiet --from "FABulous-FPGA==$ver" \
  python -I -c 'import importlib.metadata as m; print(m.version("librelane"))')" || librelane=""
echo "run-fabulous: FABulous $ver resolves librelane ${librelane:-unknown} (recorded $librelane_pin)" >&2
if [[ -n "$librelane" && "$librelane" != "$librelane_pin" ]]; then
  echo "run-fabulous: generator NOT RUN under librelane $librelane, which is not the recorded $librelane_pin ($constraints)" >&2
  exit 3
fi
scratch="$(mktemp -d)" || exit 3
trap 'rm -rf "$scratch"' EXIT
hashseed=0
tail_lines=60

if ! cp -r "$src" "$scratch/proj"; then
  echo "run-fabulous: cannot copy vendored description" >&2
  exit 3
fi
( cd "$scratch/proj" &&
  env PYTHONHASHSEED="$hashseed" UV_CONSTRAINT="$constraints" uvx --from "FABulous-FPGA==$ver" FABulous --log "$scratch/gen.log" script FABulous.tcl > "$scratch/gen.out" 2>&1 )
gen_rc=$?
if [[ $gen_rc -ne 0 ]]; then
  if [[ -s "$scratch/gen.out" ]]; then
    echo "run-fabulous: generator failed (FABulous $ver): exit $gen_rc; its last $tail_lines output lines:" >&2
    tail -n "$tail_lines" "$scratch/gen.out" >&2
  else
    echo "run-fabulous: generator failed (FABulous $ver): exit $gen_rc; it wrote no output" >&2
  fi
  exit 1
fi

# Vendored files must be byte-identical after the run; files that only exist
# in the scratch copy are generated outputs and expected. Finish the walk
# before comparing so a partial list cannot certify the vendored tree.
if ! find "$src" -type f -print0 > "$scratch/inputs"; then
  echo "run-fabulous: cannot enumerate vendored inputs" >&2
  exit 3
fi
changed=0
while IFS= read -r -d '' orig; do
  rel="${orig#"$src"/}"
  run_copy="$scratch/proj/$rel"
  if [[ ! -e "$run_copy" ]]; then
    echo "run-fabulous: vendored input missing after the run: $rel" >&2
    changed=1
    continue
  elif [[ ! -f "$run_copy" ]]; then
    echo "run-fabulous: vendored input cannot be compared: $rel" >&2
    changed=1
    continue
  fi
  rc=0
  cmp -s "$orig" "$run_copy" || rc=$?
  if [[ $rc -eq 1 ]]; then
    echo "run-fabulous: vendored input changed: $rel" >&2
    changed=1
  elif [[ $rc -ne 0 ]]; then
    echo "run-fabulous: vendored input cannot be compared: $rel" >&2
    changed=1
  fi
done < "$scratch/inputs" || exit 3
if [[ $changed -ne 0 ]]; then
  echo "run-fabulous: vendored description changed under FABulous $ver" >&2
  exit 3
fi
if [[ "$librelane" != "$librelane_pin" ]]; then
  echo "run-fabulous: generator ran with librelane ${librelane:-unknown}, not the recorded $librelane_pin: no record written" >&2
  exit 3
fi
mkdir -p "$here/records"
{ echo "# FABulous $ver generator run on rtl/common/fabulous (flow/tile/run-fabulous.sh)"
  echo "# librelane $librelane (recorded $librelane_pin, flow/fabulous-constraints.txt)"
  echo "# exit 0; no vendored file differs after the run"
  echo "# PYTHONHASHSEED=$hashseed (pinned by the wrapper so the tile order in this log is reproducible)"
  sed -e "s#$scratch#<scratch>#g" -e 's#path: /[^ ]*/#path: <host>/#' "$scratch/gen.log"; } > "$here/records/fabulous-gen.txt"
klt env-provenance scan "$here/records/fabulous-gen.txt"
