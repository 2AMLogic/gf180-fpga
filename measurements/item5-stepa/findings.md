# ADR-0007 Step A: the two-stage tile built and timed (issue #346)

Evidence-only record. `rtl/stepa/logic_tile_routed_2stage.v` is the Step A
tile of ADR-0007 Decision §2.1, built outside `rtl/common/` and taken through
synthesis, place-and-route, extraction and the pre-registered 15-corner STA.
Nothing here adopts the tile, changes a spec row or moves the item 5 grade;
`layout/`, `manifests/` and the stamped sources are untouched.

- **Date**: 2026-12-24. **Host**: dispatch worker (shared); every run one
  local, serial OpenROAD invocation in a scratch tree built by
  [`run.sh`](run.sh) (the `item5-timing-iteration` discipline). Sections 9
  and 10 were added on 2026-12-28 (issue #373, the output-stage repair
  attempt and the Step B decision).
- **Tools**: `klt 0.9.2` (the pin in `flow/pdk.json`, forced through
  `flow/klt.sh`), KLayout `0.30.12`, Yosys `0.67+post`, OpenROAD
  `26Q3-1510-g6cb3f2b704`, gf180mcuD at open_pdks `f6eeac7…`.
- **Flow**: the one Step A names — synthesis at `ss_125C_1v62` with
  `clock_period_ns 20`; P&R at `ss_125C_1v62` with `input_delay_ns 0` and
  `output_delay_ns 0` (the `v5` shape), seed 1, signals on Metal2–Metal4.
- **Graded constraint set**: every `sta-*` request is
  `item5-24um/sta-lef-only.request.json` except for the `def` and library it
  names — 20 ns on `clk`, I/O delays 0, ideal clock, all 15 corners, no
  `false_path_from`. Every run reports 15 of 15 corners `constrained`.
- **Numbers**: [summary.md](summary.md) is generated from the committed
  reports by `summarize.py` (`--check` fails when stale) and is the
  authority for every figure quoted here.

## 1. The tile

`lut4_slice_reg` is the stamped `lut4_slice` without its combinational
bypass: `out = ff_q`, always. `logic_tile_routed_2stage` adds one register
stage between the stamped switch matrix and the four BELs on `lut_in[15:0]`,
with `bel_en[3:0]` and `bel_sr[3:0]` registered in the same stage. Ports and
the 158-bit `cfg` layout are the stamped tile's; `cfg[17*i+16]` (`reg_sel`)
has no effect. A BEL output reflects the tile inputs of two clocks earlier.

Synthesis (`reports/<lib>/synth.json`, netlists under `work/<lib>/`):

| library | cells | flip-flops | cell area (µm²) | stamped tile, same flow |
|---|---:|---:|---:|---:|
| `gf180mcu_fd_sc_mcu7t5v0` | 249 | 28 | 7981.75 | 6497.79 (`v1`) |
| `gf180mcu_fd_sc_mcu9t5v0` | 249 | 28 | 10044.92 | 8419.22 (`v6`, library swap only) |

The 24 added flip-flops are the input register; the four `reg_sel` bypass
muxes are gone.

## 2. Physical results

| run | core (µm²) | die (µm²) | utilization | route DRC | antenna | unrouted | global-route overflow |
|---|---:|---:|---:|---:|---:|---:|---:|
| `7t-190x27` | 11261.4 (committed core) | 13368.8 | 78.64 % | 0 | 0 | 0 | 0 |
| `9t-205x25` | 14464.8 | 17146.1 | 82.87 % | 0 | 0 | 0 | 0 |
| `9t-190x21` (committed core) | 11261.4 | 13632.2 | — | did not complete | | | |

Detailed routing converged in both completed runs (5 iterations, 232 → 0
and 350 → 0 violations); no max-transition or max-capacitance violation.

**Floorplan.** On the 7-track library the two-stage tile fits the committed
core: 70.9 % utilized after synthesis, 78.64 % after `repair_timing`
(the committed tile is 65.65 % under the same flow). No tile feature was
removed. On the 9-track library the synthesized cell area is 89.2 % of the
committed core and OpenROAD cannot legalize it (`DPL-0038`, utilization
greater than 100 %, at `cts`; `reports/9t-190x21/par.json`). That run uses a
core of 205 × 25 sites, 14464.8 µm² against 11261.4 µm² (+28 %), the
smallest round core that keeps the pre-repair utilization near the 7-track
run's. The 9-track row 1 fallback is used here for timing, as ADR-0007
authorizes for evaluation.

## 3. Timing at 20 ns, all 15 corners

Full per-corner tables with hold slack and the baseline beside each figure:
[summary.md](summary.md). Worst setup slack in ns, LEF-only / SPEF:

| corner | 7-track stamped (`item5-24um`, SPEF from `item5-24um-fullspef`) | **7-track Step A** | 9-track stamped (`v6`, SPEF partial) | **9-track Step A** |
|---|---:|---:|---:|---:|
| `ss_125C_1v62` | −25.412 / −31.743 | **−5.207 / −8.170** | −19.852 / −20.029 | **−1.017 / −3.250** |
| `ss_n40C_1v62` | −24.075 / −30.722 | **−3.463 / −6.518** | −18.153 / −18.305 | **+0.227 / −0.792** |
| `tt_025C_1v80` | +2.361 / −0.562 | +9.747 / +8.638 | +4.379 / +4.295 | +11.402 / +10.440 |
| corners passing setup (LEF / SPEF) | 13 / 12 of 15 | **13 / 13 of 15** | 13 / 13 of 15 | **14 / 13 of 15** |

Against its fully annotated baseline, Step A recovers 23.6 ns of the 31.7 ns
gap on the target library. The 9-track baseline's SPEF run is partially
annotated (#347), so its comparison is LEF-only: 18.8 of 19.9 ns. Neither
closes. With the SPEF, both libraries fail setup at both 1.62 V slow corners:
7-track at −8.170 ns (17 endpoints, TNS −36.637 ns) and −6.518 ns (4, TNS
−24.220 ns), 9-track at −3.250 ns (24, TNS −46.192 ns) and −0.792 ns (24, TNS
−9.418 ns). Hold is positive at every corner of both runs (worst +0.0398 ns
7-track, +0.0355 ns 9-track, with the SPEF). Parasitics cost 2.96 ns (7-track)
and 2.23 ns (9-track) of worst setup slack at `ss_125C_1v62`.

**SPEF annotation.** `klt extract --parasitics --spef --def-net-names
--def-net-connections --def-pins` from each routed GDS
(`reports/<run>/extract.report.json`): **429 of 429 design nets annotated on
7-track, 445 of 445 on 9-track**, 0 reader warnings, 0 partially unannotated
drivers. Each run has one unannotated, floating driver, `clkload0/ZN`, a
clock-tree load cell whose output connects to no net, so
`check_spef_annotation.py` still exits 1 on these reports (its 30 failures are
that driver at 15 corners; no static failure). The record is
`reports/<run>/annotation-check.json`. An earlier revision of this record
extracted without `--def-pins` (361 of 429 and 377 of 445 nets) and was
optimistic; its conclusion for the 7-track library did not survive.

## 4. The worst path, split into the stages ADR-0007 names

`anatomy.tcl` (played after klt's own single-corner script) reports the worst
setup path of each stage, located by cell: the input register is the set of
top-level flip-flops, the BEL output register the flip-flop inside each
`g_slice[*]`. Worst setup slack in ns, LEF-only / SPEF:

| stage | 7-track `ss_125C_1v62` | 7-track `ss_n40C_1v62` | 9-track `ss_125C_1v62` | 9-track `ss_n40C_1v62` |
|---|---:|---:|---:|---:|
| input stage: port or cfg → u_sm input mux → input register | +7.479 / +5.541 | +7.893 / +6.291 | **−0.999 / −2.201** (20 endpoints) | +0.227 / **−0.737** (20) |
| LUT stage: input register → LUT4 → BEL output register | **−5.206 / −8.170** (4) | **−3.463 / −6.518** (4) | **−1.017 / −3.250** (4) | +1.255 / **−0.792** (4) |
| LUT stage from the LUT-init cfg ports | +3.053 / +0.824 | +3.930 / +1.795 | +5.514 / +3.736 | +7.213 / +5.559 |
| output stage: BEL output register → u_sm output mux → port | +1.116 / **−0.655** (13) | +1.884 / +0.336 | +4.008 / +1.013 | +4.981 / +2.075 |
| track-to-track hop: port → u_sm output mux → port | +8.835 / +7.280 | +9.097 / +7.644 | +10.560 / +9.092 | +10.924 / +9.482 |

There is no BEL-output-register → input-register path in the tile: the
stamped switch matrix feeds LUT inputs from the four edges' tracks only, so a
feedback route leaves the tile and comes back through a neighbour
(`stage1-loop`: no paths found). The worst hold path per stage at
`ff_n40C_5v50` is in [summary.md](summary.md); the smallest is the track hop
(+0.040 / +0.035 ns), as on the stamped tile.

**What the LUT stage is made of** (7-track, `ss_125C_1v62`, SPEF run;
arrival 24.199 ns against a 16.029 ns requirement):

| part | cells | ns |
|---|---|---:|
| input register clock-to-Q | `dffq_2` | 8.31 |
| LUT4 mux, last level | `mux4_2` | 4.93 |
| clock-enable and synchronous-reset network in front of the output register | `nand2_1`, `aoi21_1`, `nor2_1`, `aoi221_1` | 10.96 |
| output register setup | `dffq_2` | 3.97 |

The synthesized library has no flip-flop with both a clock enable and a
synchronous reset, so synthesis builds the `if (rst) … else if (ce)` of the
stamped slice as logic ahead of a plain `dffq`. That network (10.96 ns) costs
more than twice the LUT4's own mux level (4.93 ns), and the two sequential
terms alone (clock-to-Q and setup, 12.28 ns) are over half of the 20 ns
period. The 9-track worst path at this corner is a different gate chain
(5.28 ns clock-to-Q, 14.75 ns through `clkinv_1`, `oai21_1`, `oai221_1`,
`oai211_1` and `aoi221_1`, 3.23 ns setup).

**Why the 7-track output stage fails.** The 13 violating output ports at
`ss_125C_1v62` follow `dffq` → `buf_8` → `mux4_1` → `nor2_1` → `aoi21_1`; on
the worst (`w_out[0]`) that is 5.90, 2.31, 7.62, 2.86 and 1.97 ns. The stage
passes by 1.116 ns without parasitics.

**Why the 9-track input stage fails.** All 20 violating input-register
endpoints pass through a `dlyc_1` hold-fix cell (`u_sm/hold*`, 15.27 ns at
`ss_125C_1v62`, 14.03 ns at `ss_n40C_1v62` with the SPEF) that `repair_timing` inserted on
the short cfg → input-register paths to meet hold at the fast corners; the
worst hold path of that stage at `ff_n40C_5v50` is +0.166 ns and the tile's
worst, +0.028 ns, is the track hop. The faster 9-track cells need that delay
where the 7-track cells did not (7-track: no hold-fix cell, +0.128 ns on the
same stage). This is the setup-for-hold trade ADR-0007 §4.1 names; it was
measured with klt's default hold repair only.

## 5. Functional verification of the revised tile

`verification/stepa/` adapts the stamped bitstream bench to the revised cycle
semantics ([record](../../verification/stepa/records/stepa-2stage.result.json),
[transcript](../../verification/stepa/records/stepa-2stage.log)): **21 of 21
adapted runs pass on the two-stage tile** — the 15 corpus cases, `top_io` and
`top_reg` with their stamped streams, and the four `regbel` cases again as
the back-to-back enable check — and **21 of 21 negative controls fail at
simulation**: the stamped unpipelined composition on every run, and the
two-stage tile with `bel_en` left one cycle early on each `regbel` run.

Two consequences of the mandatory register show up there and are mapping
work for any adoption:

- a BEL the stamped mapping programs as combinational needs EN held at 1,
  and, when no BEL is registered, SR held at 0; the G1 tile has no constant
  source, so the bench supplies them from the harness and prints every tie
  (`TIE:` lines) and every EN / SR select it re-targets (`CFG_TIED=`);
- the stamped bench's `reg_sel` flip cannot be detected on this tile and is
  dropped by name (`DROPPED:` lines, counted in each verdict); every
  routing-select and LUT flip of the stamped rule is still detected
  (16 to 50 per run, none survived).

## 6. Outcome

- **7-track library (target): Step A fails in the LUT stage and in the output
  stage.** The LUT stage is −8.170 ns at `ss_125C_1v62` and −6.518 ns at
  `ss_n40C_1v62`; the output stage is −0.655 ns on 13 ports at
  `ss_125C_1v62`. The input stage (+5.54 ns) and the track hop (+7.28 ns)
  pass at both slow corners and hold passes at all 15.
- **9-track library: Step A fails in the LUT stage and in the input stage**
  (−3.250 and −2.201 ns at `ss_125C_1v62`, −0.792 and −0.737 ns at
  `ss_n40C_1v62`). Its output stage passes. It also needs a 28 % larger core.
- **ADR-0007's condition for Step B is not met as written.** It asks for the
  input-SM and output-SM stages to close at 20 ns with only the LUT4 stage
  failing; neither library does both. Whether Step B is evaluated anyway is
  not decided here. Its mid-LUT register splits the LUT mux tree only, not the
  enable/reset network or the clock-to-Q and setup terms of section 4, and
  does not touch the failing output or input stage.
- **T1 item 5 stays `unmet`.** No adoption record is opened; the committed
  tile, `spec/target-spec.md` and `manifests/` are unchanged.

## 7. Limits

- The SPEF comes from `klt extract`'s parasitic model with an ideal clock;
  every design net is annotated, and the one unannotated driver has no net.
- One P&R seed (1) per run at one explicit floorplan each, as the baseline;
  the 9-track hold result is klt's default `repair_timing` behaviour, not an
  explored hold-repair strategy.
- Area is reported as measured. The 7-track run holds the committed core at
  78.64 % utilization; whether that margin holds across seeds and the DRC,
  LVS and abutment checks an adoption needs was not run (ADR-0007 §3.3).
- The adapted bench settles each vector before it checks; only the `regbel`
  back-to-back check drives a registered design one vector per clock.

## 8. Reproducing

From the root of a checkout carrying these records:

```sh
tree=$(mktemp -d)
for lib in 7t 9t; do
  measurements/item5-stepa/run.sh "$tree" synth "$lib"
done
measurements/item5-stepa/run.sh "$tree" par 7t-190x27 190 27
measurements/item5-stepa/run.sh "$tree" par 9t-205x25 205 25
measurements/item5-stepa/run.sh "$tree" par 9t-190x21 190 21   # exits 1: the record of the failed run
for run in 7t-190x27 9t-205x25; do
  measurements/item5-stepa/run.sh "$tree" sta "$run"
  measurements/item5-stepa/run.sh "$tree" spef "$run"
  for corner in ss_125C_1v62 ss_n40C_1v62 ff_n40C_5v50; do
    measurements/item5-stepa/run.sh "$tree" anatomy "$run" "$corner"
    measurements/item5-stepa/run.sh "$tree" stages "$run" "$corner"
  done
done
measurements/item5-stepa/summarize.py
verification/stepa/run.sh
```

The synthesized netlists the P&R requests name are committed under `work/`;
the routed DEF and GDS are regenerated by the `par` phase.

## 9. The output-stage repair attempt (issue #373)

All twelve attempts used the baseline 7-track two-stage tile, its 190 × 27
site floorplan (11261.4 um2) and its pin constraints. For each attempt,
LEF-only and SPEF STA read the same routed DEF. Extraction used
`--def-pins`, `--def-net-names` and `--def-net-connections`. The
`requests/par-7t-190x27-*.request.json` files record the settings.

**The settings tried.** The P&R request's own clock period is the target
`repair_timing` sizes against; the graded STA stays at the pre-registered
20 ns.

| group | runs | change from the issue #346 baseline |
|---|---|---|
| seed | `s2` | seed 2 at the baseline's 20 ns |
| repair period | `p18`, `p16` | 18 and 16 ns: `repair_timing` sees the output paths as violating and upsizes them |
| repair period and seed | `p18s2`, `p18s3`, `p18s4` | 18 ns, seeds 2 to 4 |
| routing and clock knobs | `p18rc20`, `p18cts8` | 18 ns with `route_critical_nets_percentage: 20`; 18 ns with the CTS buffer `buf_8` |
| estimate and fanout | `p18icmax`, `p18mf8` | 18 ns with `pdk.interconnect_corner: max`; 18 ns with `max_fanout: 8` (a buffer tree on the 16-load BEL outputs) |
| pre-sized drivers | `sized20`, `sized18` | the synthesized netlist's 16 output cones with `aoi21_1 -> aoi21_2` and `nor2_1 -> nor2_2` ([`size-output-drivers.py`](size-output-drivers.py), `reports/7t/synth-sized.json`), at 20 and 18 ns |

**Physical results.** Every attempt routes clean on the committed core: 0
route DRC, 0 antenna, 0 unrouted, 0 global-route overflow, detailed routing
converged in 4 or 5 iterations; utilization 77.66 % to 83.26 % (baseline
78.64 %); core 11261.4 um2 and die 13368.8 um2 in all; the pin constraints
are the committed ones and `par.json` records the 193 pin positions. Every
SPEF annotates all its design nets (427 to 439 of 427 to 439) with 0 reader
warnings; the only unannotated drivers are floating clock-load cells with
no net (`clkload0/ZN`; three of them in `p18mf8`), as in the baseline
(`reports/<run>/sta-spef.report.json`; `p18s3` also has the full extraction
record, `extract.report.json`, and `annotation-check.json`, whose only
failures are that driver at 15 corners).
Hold passes at every corner of every attempt (worst +0.0379 ns, `p18s3`).

**Timing.** No attempt closes the output stage at `ss_125C_1v62`. With the
SPEF, the worst output-stage slack and its violating ports:

| attempt | `ss_125C_1v62` output stage | ports | `ss_n40C_1v62` output stage |
|---|---:|---:|---:|
| baseline `7t-190x27` | -0.655 | 13 | +0.336 |
| `s2` | -0.866 | 15 | +0.076 |
| `p18` / `p16` / `p18rc20` | -0.433 / -0.417 / -0.433 | 5 / 5 / 5 | +0.472 / +0.486 / +0.472 |
| `p18s2` / `p18s3` / `p18s4` | -0.478 / **-0.341** / -0.370 | 6 / **3** / 5 | +0.542 / +0.541 / +0.535 |
| `p18cts8` | -0.436 | 5 | +0.467 |
| `p18icmax` | -3.467 | 16 | -2.321 (16) |
| `p18mf8` | -1.659 | 16 | -0.491 (3) |
| `sized20` / `sized18` | -1.578 / -1.742 | 16 / 14 | -0.154 (2) / -0.277 (1) |

The best attempt, `p18s3` (repair period 18 ns, seed 3), leaves three ports
at `ss_125C_1v62`: `s_out[2]` -0.341 ns, `w_out[2]` -0.29 ns, `e_out[2]`
-0.23 ns; its LUT stage is -8.072 ns on the four BEL output registers, the
input stage +5.805 ns and the track hop +8.129 ns. Without parasitics that
attempt passes the output stage by 1.28 ns (18.72 ns worst arrival): the
SPEF costs the output paths 1.6 to 1.8 ns, spread over all five cells
(+0.24 to +0.43 ns each), where the LUT stage's parasitic cost is 2.9 ns.
The input switch matrix and the track hop pass at both slow corners in
every attempt. The LUT stage is unchanged by any of it (-7.8 to -8.4 ns),
as expected: nothing here touches it.

**Why the output stage resists.** The baseline and the selected repair share a
five-cell output path: BEL output register (`dffq_1` 5.9 ns or `dffq_2` 6.4 to
6.5 ns clock-to-Q) -> the fanout buffer on the BEL output (2.3 to 2.9 ns)
-> the `mux4` of the 7:1 output mux on its data input (7.4 to 7.8 ns) ->
`nor2` (1.8 to 2.9 ns) -> `aoi21` (1.0 to 2.0 ns). Four measured facts
bound what sizing can do to it at 1.62 V:

1. **The `mux4` is intrinsic-dominated on the data input.** `mux4_2` is
   7.72 to 7.78 ns where `mux4_1` was 7.62 ns (SPEF), so the repair's
   upsizing of that cell buys nothing; the level's 4:1 select from the
   switch matrix is the stamped RTL's.
2. **The fanout buffer is the repair's weakest choice.** Each BEL output is
   a data input of all 16 output muxes, so it needs one. In the baseline
   `repair_design` chose `buf_8` (2.31 ns); under a repair period
   `repair_timing` splits the 16 loads and puts a `clkbuf_3` (`clone7`,
   2.82 to 2.86 ns) on the critical half, 0.5 ns slower than what it
   replaced. On the selected route that difference exceeds the
   0.341 ns setup deficit. The changed placement and loads also affect
   the other cells on the path.
3. **The repair sizes against placement-estimated parasitics and never
   again.** In klt 0.9.2's route stage `global_route` is followed by
   `detailed_route` and metrics, with no `repair_timing` pass against the
   global-route estimate or the extracted parasitics, and the request has
   no setup margin (`2AMLogic/klayout-tools#8464`). So the output paths
   were sized to an estimate 1.6 to 1.8 ns optimistic, and no setting of
   the estimate fixed that: `interconnect_corner: max` made the repair
   remove the fanout buffer altogether (clock-to-Q 12.06 ns, -3.467 ns on
   all 16 ports).
4. **Pre-sizing the drivers by hand is not predictable either.** With the
   last two gates of every output cone pre-sized (`sized*`), the placement
   changed and the same `dffq_1` came out at 9.22 ns clock-to-Q and the
   `aoi21_2` at 2.81 ns: -1.6 to -1.7 ns. `max_fanout: 8` built the buffer
   tree and left the register driving 9.5 ns of it (-1.659 ns). The CTS
   buffer (`buf_8`) and the critical-net routing percentage changed
   nothing measurable; `p18rc20` is bit-identical to `p18`.

**Verdict.** None of the twelve configurations closed the output switch
matrix at 20 ns on the tested floorplan. The best, `7t-190x27-p18s3`,
misses setup at `ss_125C_1v62` on `s_out[2]` (−0.341 ns), `w_out[2]`
(−0.29 ns) and `e_out[2]` (−0.23 ns). The
[stage report](reports/7t-190x27-p18s3/anatomy/stages-ss_125C_1v62-spef.txt)
identifies those ports and the four failing LUT register endpoints.
The [selected repair timing](summary.md#selected-repair-timing-7t-190x27-p18s3)
gives both whole-tile slacks at each corner and the determining corners and
paths for each stage, including LUT configuration paths.

To reproduce the selected route and its stage reports from the repository
root, use a fresh scratch tree.

```bash
tree="$(mktemp -d)"
flow=measurements/item5-stepa/run.sh
run=7t-190x27-p18s3
"$flow" "$tree" synth 7t
"$flow" "$tree" par "$run"
"$flow" "$tree" sta "$run"
"$flow" "$tree" spef "$run"
for corner in $(jq -r '.pdk.corners[]' measurements/item5-24um/sta-lef-only.request.json); do
  "$flow" "$tree" anatomy "$run" "$corner"
  "$flow" "$tree" stages "$run" "$corner"
done
```

## 10. The Step B decision (issue #373)

ADR-0007 §2.2 requires the input and output switch matrices to close at
20 ns with the LUT stage alone failing setup at `ss_125C_1v62`. The
three output failures on the selected route leave this condition unmet.
Step B was skipped. See the [per-run gate results](summary.md#the-step-b-gate).

## 10. The setup-margin experiment at klt 0.10.14 (issue #377)

Full tables: [`setup-margin.md`](setup-margin.md), generated from the records
by [`summarize-setup-margin.py`](summarize-setup-margin.py). All runs use the
committed 7-track netlist, the 190 x 27 floorplan, the same pin constraints and
seed 3. Each is graded at 20 ns on its own routed DEF and SPEF, 15 corners.

**Control.** The `p18s3` request (18 ns repair period, no margin) at klt 0.10.14
gives -0.306 ns output-stage setup on 3 ports at `ss_125C_1v62`, against
-0.341 ns on 3 ports at klt 0.9.2. The LUT stage moved the other way, -8.072 to
-8.447 ns. Worst hold is +0.0379 ns in both.

**Margins on that base change nothing.** `setup_margin_ns` of 0.5, 1 and 2
reach `repair_timing` (klt echoes each with `parasitic_basis: placement`) and
each produces the control's routed DEF. At an 18 ns repair period all 20
endpoints already violate on the placement estimate, so the margin adds none
(`reports/7t-sm377-*/repair-log.txt`).

**Supplementary group at a 20 ns repair period.** This is beyond the issue's
sweep, run to separate "the margin does nothing" from "it does nothing here".
It has its own no-margin control. Output-stage setup at `ss_125C_1v62` goes
-0.713 ns (7 ports) with no margin, -0.247 ns (4) at 1 ns, and -0.216 ns (4) at
2 and 4 ns, which give one routed DEF. The margin works there and then
saturates.

**Outcome.** No attempt closes the output stage. The best is -0.216 ns,
`g_slice[1].u_slice/_34_` to `w_out[2]` at `ss_125C_1v62`, with 4 violating
ports. All eight runs route with 0 DRC, 0 antenna and 0 unrouted, annotate every
design net with 0 reader warnings, and pass hold at all 15 corners. The LUT
stage stays near -8 ns, so ADR-0007 §2.2 is still not met. No tile, spec or
signoff file changes.

One operator error is on the record: the first 2 ns run failed in the route
stage because another run's STA phases shared its scratch tree and removed
`requests/.klt` under it. It was rerun alone in its own tree; only the rerun is
committed.

## 11. 9-track hold repair at klt 0.10.14 (issue #380)

The `9t-380-control` and `9t-380-nodly` runs use the same synthesis netlist
and 205 × 25 site core. Excluding `__dly*` removes 20 delay instances. At
`ss_125C_1v62` the extracted input-stage slack improves from −2.429523 ns
to +9.545868 ns. The output stage passes at +2.591795 ns and the LUT stage
fails at −2.845669 ns. All 15 corners pass hold. This run meets the Step B
gate in ADR-0007 §2.2.

The [three-stage evaluation](../item5-stepb/README.md) and
[per-stage measurements](../item5-stepb/summary.md) record the resulting
7-track and 9-track routes. Both still miss setup on the first LUT level at
the two 1.62 V corners with extracted parasitics.
