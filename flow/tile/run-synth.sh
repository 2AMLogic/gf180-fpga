#!/usr/bin/env bash
# T1 item 1 (design sources): synthesize logic_tile_routed onto
# gf180mcu_fd_sc_mcu7t5v0 at tt_025C_5v00 and pin the gate-level netlist.
#
#   flow/tile/run-synth.sh           regenerate netlist/ and records/ in place
#   flow/tile/run-synth.sh --check   re-synthesize into a scratch dir and exit
#                                    3 if the committed netlist is stale;
#                                    writes nothing under flow/tile/
# Both modes exit 1, writing nothing, when klt fails or its response names no
# readable netlist (relative, resolving inside the scratch root).
#
# Single local `klt synthesize` run; not a grid. Needs the pinned PDK
# (flow/setup-pdk.sh) plus jq and yosys on PATH (klt comes from flow/klt.sh).
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$here/../pdk-root.sh" || exit 2
pdk_init || exit 2
check=0
[[ "${1:-}" == "--check" ]] && check=1

source "$here/../klt.sh" || exit 2
source "$here/../report-paths.sh" || exit 2

repo="$(git -C "$here" rev-parse --show-toplevel)"
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

# klt resolves sources relative to the request and writes .klt/ beside it, so
# run from a scratch copy of the request laid out like flow/tile/. The copy's
# own Git root is what klt reports paths against.
run_root="$scratch/flow/tile"
mkdir -p "$run_root"
cp "$here/synth.json" "$run_root/synth.json"
ln -s "$repo/rtl" "$scratch/rtl"
( cd "$run_root" && git init -q . >/dev/null 2>&1
  klt synthesize --format json synth.json > "$scratch/resp.json" ) || {
  echo "run-synth: klt synthesize failed" >&2; exit 1; }

# klt names the netlist it wrote in its response, repo-relative to that Git
# root (the smoke runner stages the same field, flow/smoke/run-smoke.sh). Take
# the file from there, never the newest match in the run tree: modification
# time is not this run's verdict, and the record must describe the netlist
# that was pinned.
net_rel="$(jq -er '.netlist_path | select(.scope == "repo") | .path | strings' "$scratch/resp.json")" || net_rel=""
if [[ -z "$net_rel" ]]; then
  echo "run-synth: the klt response names no repo-scoped netlist_path" >&2; exit 1
fi
# The named file must be a relative path that resolves, symlinks and ".."
# included, to a readable regular file inside the run root.
root_real="$(realpath -e -- "$run_root")" || { echo "run-synth: cannot resolve the scratch root" >&2; exit 1; }
net=""
if [[ "$net_rel" != /* ]]; then
  net="$(realpath -e -- "$run_root/$net_rel" 2>/dev/null)" || net=""
fi
if [[ -z "$net" || "$net" != "$root_real"/* ]]; then
  echo "run-synth: the netlist the klt response names is not under the scratch root: $net_rel" >&2
  exit 1
fi
if [[ ! -f "$net" || ! -r "$net" ]]; then
  echo "run-synth: the netlist the klt response names is not a readable file: $net_rel" >&2
  exit 1
fi

if [[ $check -eq 1 ]]; then
  committed="$here/netlist/logic_tile_routed_synth.v"
  if [[ -f "$committed" ]]; then
    cmp_rc=0
    cmp -s "$net" "$committed" || cmp_rc=$?
    [[ $cmp_rc -eq 0 ]] && exit 0
    if [[ $cmp_rc -ne 1 ]]; then
      echo "run-synth: could not compare the netlist with the committed one (cmp exit $cmp_rc)" >&2
      exit 1
    fi
  fi
  echo "run-synth: committed netlist is stale vs. re-synthesis" >&2
  exit 3
fi

mkdir -p "$here/netlist" "$here/records"
# Stage beside the target and rename, so a failed copy leaves the prior
# netlist in place and no record is published for it.
staged="$here/netlist/.logic_tile_routed_synth.v.new"
if ! { cp -- "$net" "$staged" && mv -f -- "$staged" "$here/netlist/logic_tile_routed_synth.v"; }; then
  rm -f -- "$staged"
  echo "run-synth: could not copy the netlist the klt response names" >&2
  exit 1
fi
# Records are committed evidence: repo-relative paths, symbolic $PDK_ROOT,
# and no per-run scratch location (klt env-provenance scan).
report_path_rewrite "$repo" "$PDK_ROOT" "$scratch" \
  < "$scratch/resp.json" > "$here/records/synth.json"
klt env-provenance scan "$here/records/synth.json"
