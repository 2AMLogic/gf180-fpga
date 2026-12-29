#!/usr/bin/env bash
# Replay Step B and require a behavioral verdict from every negative control.
set -euo pipefail
cd "$(dirname "$0")/../.."
result="${1:-verification/stepb/sim_build/result.json}"
python3 -I verification/runner.py --vvp verification/stepb/benches.json --result "$result"
python3 -I verification/check_result.py "$result"
jq -e '(.runs | length) == 21 and all(.runs[];
  .negative_control.reason | startswith("FAIL: tb_logic_tile_3stage_bitstream[")
  and test("[1-9][0-9]* failures, [0-9]+ perturbations survived"))' "$result" >/dev/null
