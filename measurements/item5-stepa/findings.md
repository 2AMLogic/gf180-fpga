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

| corner | 7-track stamped (`item5-24um`) | **7-track Step A** | 9-track stamped (`v6`) | **9-track Step A** |
|---|---:|---:|---:|---:|
| `ss_125C_1v62` | −25.412 / −25.918 | **−5.207 / −5.207** | −19.852 / −20.029 | **−1.017 / −1.017** |
| `ss_n40C_1v62` | −24.075 / −24.503 | **−3.463 / −3.463** | −18.153 / −18.305 | **+0.227 / +0.227** |
| `tt_025C_1v80` | +2.361 / +2.117 | +9.747 / +9.747 | +4.379 / +4.295 | +11.402 / +11.402 |
| corners passing setup | 13 of 15 | **13 of 15** | 13 of 15 | **14 of 15** |
| worst hold slack (LEF / SPEF) | +0.0312 / +0.0397 | +0.0312 / +0.0398 | +0.0283 / +0.0342 | +0.0283 / +0.0355 |

Step A recovers 20.7 ns of the 25.9 ns gap on the target library and 19.0 ns
on the 9-track library. Neither closes: 7-track fails setup at both 1.62 V
slow corners (4 endpoints each, TNS −20.176 / −13.687 ns), 9-track at
`ss_125C_1v62` (24 endpoints, TNS −23.968 ns). Hold is positive at every
corner of both runs. The SPEF and LEF-only setup numbers are identical
because the worst paths lie inside the BEL, whose nets the SPEF does not
annotate (below); the one stage with annotated nets, the output stage,
loses 0.35 ns to parasitics (7-track, +1.116 → +0.763 ns).

**SPEF annotation.** `klt extract --parasitics --spef` from each routed GDS
(`reports/<run>/extract.report.json`, 1162 and 1274 parasitic nets):
**361 of 429 design nets annotated on 7-track (68 without), 377 of 445 on
9-track (68 without)**; 69 unannotated drivers, 1070 reader warnings,
`annotation_complete: false`, in both SPEF runs. The unannotated nets are the
BEL-internal ones (#347, not fixed here), so every SPEF figure is a lower
bound on parasitic impact.

## 4. The worst path, split into the stages ADR-0007 names

`anatomy.tcl` (played after klt's own single-corner script) reports the worst
setup path of each stage, located by cell: the input register is the set of
top-level flip-flops, the BEL output register the flip-flop inside each
`g_slice[*]`. Worst setup slack in ns, LEF-only / SPEF:

| stage | 7-track `ss_125C_1v62` | 7-track `ss_n40C_1v62` | 9-track `ss_125C_1v62` | 9-track `ss_n40C_1v62` |
|---|---:|---:|---:|---:|
| input stage: port or cfg → u_sm input mux → input register | +7.479 / +7.479 | +7.893 / +7.893 | **−0.999 / −0.999** (20 endpoints) | +0.227 / +0.227 |
| LUT stage: input register → LUT4 → BEL output register | **−5.206 / −5.206** (4) | **−3.463 / −3.463** (4) | **−1.017 / −1.017** (4) | +1.255 / +1.255 |
| LUT stage from the LUT-init cfg ports | +3.053 / +3.053 | +3.930 / +3.930 | +5.514 / +5.514 | +7.213 / +7.213 |
| output stage: BEL output register → u_sm output mux → port | +1.116 / +0.763 | +1.884 / +1.586 | +4.008 / +3.604 | +4.981 / +4.636 |
| track-to-track hop: port → u_sm output mux → port | +8.835 / +8.292 | +9.097 / +8.638 | +10.560 / +10.156 | +10.924 / +10.579 |

There is no BEL-output-register → input-register path in the tile: the
stamped switch matrix feeds LUT inputs from the four edges' tracks only, so a
feedback route leaves the tile and comes back through a neighbour
(`stage1-loop`: no paths found). The worst hold path per stage at
`ff_n40C_5v50` is in [summary.md](summary.md); the smallest is the track hop
(+0.040 / +0.035 ns), as on the stamped tile.

**What the LUT stage is made of** (7-track, `ss_125C_1v62`, SPEF run;
arrival 21.285 ns against a 16.078 ns requirement):

| part | cells | ns |
|---|---|---:|
| input register clock-to-Q | `dffq_2` | 6.09 |
| LUT4 mux, last level | `mux4_2` | 6.21 |
| clock-enable and synchronous-reset network in front of the output register | `nand2_1`, `aoi21_1`, `nor2_1`, `aoi221_1` | 8.98 |
| output register setup | `dffq_2` | 3.92 |

The synthesized library has no flip-flop with both a clock enable and a
synchronous reset, so synthesis builds the `if (rst) … else if (ce)` of the
stamped slice as logic ahead of a plain `dffq`. That network (8.98 ns) costs
more than the LUT4's own mux level (6.21 ns), and the two sequential terms
alone (clock-to-Q and setup, 10.01 ns) are half of the 20 ns period. On the
9-track library the same parts are 5.15, 4.92, 7.91 and 3.04 ns (arrival
17.976 ns, requirement 16.959 ns).

**Why the 9-track input stage fails.** All 20 violating input-register
endpoints pass through a `dlyc_1` hold-fix cell (`u_sm/hold*`, 14.90 ns at
`ss_125C_1v62`, 13.73 ns at `ss_n40C_1v62`) that `repair_timing` inserted on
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

- **7-track library (target): Step A fails only in the LUT stage.** The
  input stage (+7.48 ns), the output stage (+0.76 ns with the SPEF) and the
  track hop (+8.29 ns) pass at both slow corners and hold passes at all 15;
  the LUT stage is −5.207 ns at `ss_125C_1v62` and −3.463 ns at
  `ss_n40C_1v62`. That is ADR-0007's condition for Step B. Section 4 bounds
  what Step B can recover on this library: its mid-LUT register splits the
  6.21 ns mux level, not the 8.98 ns enable/reset network nor the 10.01 ns of
  clock-to-Q and setup that follow it.
- **9-track library: Step A fails elsewhere as well.** The LUT stage fails
  (−1.017 ns) and so does the input stage (−0.999 ns, 20 endpoints, through
  the hold-fix delay cells). It also needs a 28 % larger core. Step B alone
  would not close 20 ns on this library either.
- **T1 item 5 stays `unmet`.** No adoption record is opened; the committed
  tile, `spec/target-spec.md` and `manifests/` are unchanged.

## 7. Limits

- SPEF runs annotate 361 of 429 and 377 of 445 design nets; the BEL-internal
  nets are unannotated, so the LUT-stage figures carry no parasitics at all
  and every SPEF number is a lower bound (#347).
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
