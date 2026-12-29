# ADR-0007 Step B evaluation

**Step B closes 13 of 15 corners with extracted parasitics on each library.**
Both designs pass all 15 with LEF-only timing, and hold passes in both models.
The middle-register input path sets the worst setup slack on both designs.

| Step B | Hot 1.62 V SPEF setup | Cold 1.62 V SPEF setup | Minimum SPEF hold |
| --- | ---: | ---: | ---: |
| 9-track | −0.553628 ns (9 endpoints) | −0.066041 ns (2 endpoints) | +0.03515 ns |
| 7-track | −1.056406 ns (20 endpoints) | −0.545089 ns (16 endpoints) | +0.03890 ns |

On 9-track the hot path takes 7.915283 ns clock-to-Q, 8.414622 ns through
the first LUT mux and 2.368857 ns through hold buffer `u_mid/hold62`, with
1.854866 ns of library setup. The second LUT level including CE/SR gating
has +1.657654 ns hot setup slack. On 7-track, all 16 first-level results and
all four final BEL registers miss hot setup. The second-level data path
misses by 0.723977 ns while the direct CE and SR paths have +2.867949 ns
and +6.012415 ns slack. These are measurements of one routed floorplan and
seed per library for the follow-up decision on #27.

## Step A gate

The 9-track Step A hold-repair comparison meets ADR-0007 §2.2's condition for
building the three-stage tile. Earlier Step A runs left at least one
switch-matrix boundary failing. In the new control, the hot 1.62 V input path
still fails by 2.429523 ns. Excluding `gf180mcu_fd_sc_mcu9t5v0__dly*` from
repair eliminates all 20 delay cells. OpenROAD uses ordinary buffers on the
hold paths. Hot-corner SPEF input and output setup slacks are +9.545868 ns and
+2.591795 ns. The LUT stage alone fails setup (−2.845669 ns), and hold passes
at all 15 corners in both timing models. This two-run comparison uses the
existing synthesized 9-track netlist and the same 205 × 25 site floorplan,
pin locations, seed and P&R constraints.

[Per-stage minima, per-corner tile slacks, reports and critical-path delays](summary.md) ·
[Prior Step A measurements](../item5-stepa/findings.md) ·
[ADR-0007](../../spec/decisions/0007-tile-change-for-20ns-timing-closure.md)

## Three-stage tile

At the first edge the tile captures switch-matrix data, enables and resets.
At the second edge, each BEL registers four LUT quarter results, its upper
two address bits, enable and reset. At the third edge, the upper address
selects a quarter and the output register applies synchronous reset with
priority over enable. Track-to-track routes stay combinational.

The shared bitstream bench checks the two early edges and updates a
cycle-accurate reference on every edge for the back-to-back registered BEL
cases. The stamped corpus, configuration layout, truth-table mutations and
control ties are the same as Step A. All 21 positive cases pass. The 15
two-stage substitutions, two unpipelined substitutions and four early-enable
controls each produce a behavioral mismatch.

[RTL](../../rtl/stepb) · [Bench table](../../verification/stepb/benches.json) ·
[Functional verdicts](../../verification/stepb/records/stepb-3stage.result.json)

## Physical comparison

Both libraries map four 4:1 muxes before the middle registers and one 4:1 mux
after them. The 9-track run uses the Step A exclusion, seed 1 and a 20 ns
repair period. The 7-track comparison carries forward the best measured Step A
output repair settings from `7t-sm377-p20m2` (seed 3, 20 ns repair period,
2 ns setup margin). These settings affect P&R only.

The added registers increase mapped cell area from 7,981.75 to 9,878.40 µm²
on 7-track and from 10,044.92 to 12,370.58 µm² on 9-track. We chose larger
cores to keep the initial cell-to-core area ratio near each Step A value.
The core grows from 190 × 27 to 212 × 30 sites on 7-track and from 205 × 25
to 228 × 28 on 9-track. The summary gives die area and final utilization for
each routed run.

The stage reports separate lower-address to first-level LUT paths
(`lut-level1`), LUT-init ports to first-level registers (`lut-cfg`), and
the pass-through registers for the upper address and controls (`mid-align`).
The final level is split by launch source into data/select (`lut-level2`),
enable (`bel-ce`), reset (`bel-sr`) and the output register's own
hold-value feedback (`bel-feedback`). `stage1-loop` has no physical path in
this tile. The worst setup and hold slack across these groups reconcile with
whole-tile STA at every corner.

OpenROAD reports zero route DRC, antenna and unrouted-net counts on all
four DEFs. Its P&R status is `ok_partial` for the tech LEF's unsupported
`LEF58_EOLENCLOSURE` property on Via1–Via4. Every design net has a SPEF
capacitance block and every DEF pin is a SPEF port. The STA reports separately
identify the floating, netless clock-load outputs.

## Reproduction

Use the PDK revision in `flow/pdk.json`, klt 0.10.14, KLayout 0.30.14 and
OpenROAD `26Q3-1510-g6cb3f2b704`. Run these commands from the checkout root.
Each route gets its own fresh scratch tree.

```bash
set -euo pipefail
scratch=$(mktemp -d)
flow=measurements/item5-stepa/run.sh
corners=$(jq -r '.pdk.corners[]' measurements/item5-24um/sta-lef-only.request.json)

replay() {
    local run=$1 tree="$scratch/$1"
    shift
    if [[ ${1:-} == --stepb ]]; then
        "$flow" "$@" "$tree" synth "${run%%-*}"
    fi
    for phase in par sta spef; do
        "$flow" "$@" "$tree" "$phase" "$run"
    done
    for corner in $corners; do
        "$flow" "$@" "$tree" stages "$run" "$corner"
    done
}

replay 9t-380-control
replay 9t-380-nodly
replay 7t-212x30 --stepb
replay 9t-228x28 --stepb
```

Each run uses `--report-parasitics slim` for its extraction JSON, stored with
`gzip -n -9` beside the full SPEF. The summary check matches the extraction
and SPEF STA reports to the committed SPEF and checks the P&R request's seed,
clock period and timing repair margins against the route report. These
commands check the committed evidence and replay the functional suite.

```bash
python3 -I measurements/item5-stepb/summarize.py --check
python3 -I -m unittest discover -s measurements/item5-stepb
verification/lint_rtl.sh
verification/stepb/run.sh
```
