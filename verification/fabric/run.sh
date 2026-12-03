#!/usr/bin/env bash
# Replay the 2x2 fabric bitstream bench (spec row 7, issue #254) and refresh
# the committed record under verification/fabric/records/:
#   bitstream-2x2.result.json  runner verdict (per-leg pass/fail, tools, commit)
#   bitstream-2x2.paths.txt    bench transcript: one CFG:/PATH: pair per route
# Exits 0 only if the good fabric passes and the crossed-seam control fails.
# Needs only iverilog/vvp; no PDK.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
rec=verification/fabric/records
mkdir -p "$rec"
python3 -I verification/runner.py --vvp verification/fabric/benches.json --result "$rec/bitstream-2x2.result.json"
sed "s|$root/||" verification/fabric/sim_build/fabric_2x2_bitstream/good/sim.log > "$rec/bitstream-2x2.paths.txt"
