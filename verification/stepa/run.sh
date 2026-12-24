#!/usr/bin/env bash
# Replay the two-stage tile bitstream bench (ADR-0007 Step A, issue #346) and
# refresh the committed record under verification/stepa/records/:
#   stepa-2stage.result.json   runner verdict (per-leg pass/fail, tools, commit)
#   stepa-2stage.log           bench transcript (TIE:/DROPPED:/PASS:/FAIL: lines)
# Exits 0 only if every adapted test passes on the two-stage tile and every
# negative control (the unpipelined stamped tile; bel_en one cycle early)
# fails at simulation. Needs only iverilog/vvp; no PDK.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
rec=verification/stepa/records
mkdir -p "$rec"
python3 -I verification/runner.py --vvp verification/stepa/benches.json --result "$rec/stepa-2stage.result.json"
for f in verification/stepa/sim_build/*/good/sim.log verification/stepa/sim_build/*/broken/sim.log; do
  echo "=== ${f#verification/stepa/sim_build/}"
  grep -E "^(CFG|CFG_TIED|TIE|DROPPED|SURVIVED|PASS|FAIL|two-stage|baseline)" "$f" || true
done > "$rec/stepa-2stage.log"
