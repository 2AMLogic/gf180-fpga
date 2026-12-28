#!/usr/bin/env bash
# Replay the three-stage Step B tile bitstream bench (ADR-0007 Step B, issue #373) and
# refresh the committed record under verification/stepb/records/:
#   stepb-3stage.result.json   runner verdict (per-leg pass/fail, tools, commit)
#   stepb-3stage.log           bench transcript (TIE:/DROPPED:/PASS:/FAIL: lines)
# Exits 0 only if every adapted test passes on the three-stage tile and every
# negative control (the unpipelined stamped tile; the Step A two-stage tile;
# EN / SR one cycle early; the level-2 select misaligned) fails at
# simulation. Needs only iverilog/vvp; no PDK.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
rec=verification/stepb/records
mkdir -p "$rec"
python3 -I verification/runner.py --vvp verification/stepb/benches.json --result "$rec/stepb-3stage.result.json"
for f in verification/stepb/sim_build/*/good/sim.log verification/stepb/sim_build/*/broken/sim.log; do
  echo "=== ${f#verification/stepb/sim_build/}"
  grep -E "^(CFG|CFG_TIED|TIE|DROPPED|SURVIVED|PASS|FAIL|two-stage|baseline)" "$f" || true
done > "$rec/stepb-3stage.log"
