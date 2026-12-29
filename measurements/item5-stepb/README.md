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

## Physical checks on the 9-track three-stage tile

**The `9t-228x28` route passed curated DRC, tap distance, gate-level LVS and
supply ERC.** Replaying the seed-1 request on the committed synthesis netlist
reproduced the routed DEF and as-built Verilog byte for byte. The GDS SHA-256
also matched `provenance.input.content_hash` in the committed extraction
report. The replay used OpenROAD `26Q3-1510-g6cb3f2b704`, klt 0.10.14,
KLayout 0.30.14 and gf180mcuD at open_pdks `f6eeac7`.
[Request, DEF, Verilog and GDS digests](reports/9t-228x28/physical/replay.json)

| Check | Result on the replayed GDS |
| --- | --- |
| [Curated gf180mcu DRC](reports/9t-228x28/physical/drc.json) | `clean`, 0 violations, `rule_counts: {}`. |
| [N-well tap distance, DF.13](reports/9t-228x28/physical/tap-nwell.json) | Worst-case upper bound **11.827 µm** against 15 µm, measured within each of 14 n-well islands. |
| [Substrate tap distance, DF.14](reports/9t-228x28/physical/tap-psub.json) | Worst-case upper bound **11.684 µm** against 15 µm across the substrate. Both measurements cover every point of the selected active geometry at the requested 24 µm tap pitch. |
| [LVS against the as-built netlist](reports/9t-228x28/physical/lvs.json.gz) | `match`, 0 errors with the 9-track cells abstracted. The separate `power_connectivity` check found VDD and VSS on their expected nets across 766 instances, with 0 findings. |
| [Supply ERC](reports/9t-228x28/physical/erc.json) | `erc_status: clean`, 0 findings. VDD and VSS each matched one expected island. Both tie checks and the through-substrate supply-short check ran. |
| [2×2 pin alignment](reports/9t-228x28/physical/replay.json) | All four bits of each mated group aligned at 0.000 µm delta (0.01 µm tolerance). Entry pairs 0/1 and 2/3 mate north/south. Pairs 4/5 and 6/7 mate east/west. This measures opposite-edge coordinates on one tile. |

**DRC coverage.** The deck checked 84 rules. The 63 entries in `rules_skipped`
include 61 with `no_applicable_geometry` and the two LV tap-distance rules
with `inapplicable_empty_checked_region`. It lists 730 `unmodeled_rules`,
including `DV.3` and `PL.5a_MV`. Both MV tap-distance rules disclose
`whole_polygon_selection` (a long active polygon can pass when only one end
is near a tap) and `non_complement_voltage_selection` (some active can fall
outside both voltage selections). The separate tap-distance measurements
above use the Comp, implant and n-well layers directly. The stream layers
without rules are `0/0`, `21/10`, `34/10`, `36/10`, `42/10`, `63/63`,
`81/10` and `204/10`. The report gives every rule ID and the Dualgate
voltage-domain warning. [Full deck coverage](reports/9t-228x28/physical/drc.json)

**Tie coverage.** ERC checked Comp ∩ Nplus in drawn n-well to VDD, and
Comp ∩ Pplus outside n-well to VSS. The substrate assertion uses the 15
full-width rectangles between the 14 merged n-well bounding boxes and the
outer edges of drawn LVPWELL (`204/0`). Each rectangle lies within LVPWELL
and must contain a tap reaching VSS. The boxes cover all 2,176.096 µm² of
Comp outside n-well (`uncovered_tap_area_um2: 0`, fraction 0).
The fraction of the top-cell extent outside the boxes is 0.591214.
ERC also lists `21/10`, `63/63` and `204/10` without a layer declaration.
[9-track supply spec](requests/erc-9t-228x28.spec.json) · [ERC coverage](reports/9t-228x28/physical/erc.json)

**Supply-cut control.** The first Metal1 VDD rail, at y = 10.08 µm, has
three feeds at x = 33.04, 77.84 and 122.64 µm. Removing the ten Via1 cuts
at each feed preserves the metal pads and isolates the rail. With the same
netlist and supply expectations, 57 cell VDD pins now reach the unnamed
net `$76`, including `gf180mcu_fd_sc_mcu9t5v0__aoi21_1_1`. Signal LVS
still reports `match`. The power check reports `mismatch` with one
`power.unexpected_pin_net` finding. Restoring the three Via1 arrays
reconnects that rail. The intact route passes with the committed PDN request.
[Control report](reports/9t-228x28/physical/cut-vdd.lvs.json.gz) · [LVS request](requests/lvs-9t-228x28.request.json)

To replay just these checks from the checkout root, route the committed
netlist in a fresh scratch tree. The physical check script writes the
physical reports under `$tree/measurements/item5-stepb/reports/9t-228x28/physical/`.

```bash
tree=$(mktemp -d)
measurements/item5-stepa/run.sh --stepb "$tree" par 9t-228x28
measurements/item5-stepb/run-physical.sh "$tree"
```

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
