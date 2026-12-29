#!/usr/bin/env bash
# Replay the three-stage 2x2 fabric bench (ADR-0007, issue #386) and refresh the
# committed record under verification/fabric_stepb/records/:
#   bitstream-2x2-3stage.result.json  runner verdict (per-leg pass/fail, tools, commit)
#   bitstream-2x2-3stage.paths.txt    bench transcript: one CFG:/PATH: pair per route
# Exits 0 only if the good fabric passes and both controls fail at simulation.
# Needs only iverilog/vvp; no PDK.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
rec=verification/fabric_stepb/records
mkdir -p "$rec"
python3 -I verification/runner.py --vvp verification/fabric_stepb/benches.json --result "$rec/bitstream-2x2-3stage.result.json"
sed "s|$root/||" verification/fabric_stepb/sim_build/fabric_2x2_3stage_crossed_seam/good/sim.log > "$rec/bitstream-2x2-3stage.paths.txt"
