# ADR-0007 Step A: the two-stage tile built and timed (issue #346)

Evidence-only record. `rtl/stepa/logic_tile_routed_2stage.v` is the Step A
tile of ADR-0007 Decision §2.1, built outside `rtl/common/` and taken through
synthesis, place-and-route, extraction and the pre-registered 15-corner STA.
Nothing here adopts the tile, changes a spec row or moves the item 5 grade;
`layout/`, `manifests/` and the stamped sources are untouched.

- **Date**: 2026-12-24. **Host**: dispatch worker (shared); every run one
  local, serial OpenROAD invocation in a scratch tree built by
  [`run.sh`](run.sh) (the `item5-timing-iteration` discipline).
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
