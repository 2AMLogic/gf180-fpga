# ADR-0007 Step B: the three-stage tile built, verified and timed (issue #373)

Evidence-only record, and a trial **not reached through the gate**. The
issue's rule is to proceed to Step B only if the repaired Step A shows every
non-LUT path and hold nonnegative at all 15 corners with the LUT stage alone
failing at `ss_125C_1v62`; the Step A repair ([`item5-stepa/findings.md`](../item5-stepa/findings.md)
section 9) leaves the output stage at -0.341 ns on three ports, so the gate
is unmet. This record is the trial built and timed while those attempts ran,
kept because it answers the question the gate guards and because ADR-0007
Decision section 4.1 asks for Step B failure records before a corner-set
proposal. Nothing here adopts the tile, changes a spec row or moves the item
5 grade; `layout/`, `manifests/` and the stamped sources are untouched.

- **Date**: 2026-12-28. **Host**: dispatch worker (shared); every run one
  local, serial OpenROAD invocation in a scratch tree built by
  [`../item5-stepa/run.sh`](../item5-stepa/run.sh), which builds both tiles
  (`7tb` selects this one). Tools as in Step A: `klt 0.9.2`, OpenROAD
  `26Q3-1510-g6cb3f2b704`, gf180mcuD at open_pdks `f6eeac7…`.
- **Flow**: the Step A flow with the repair period of the best Step A
  attempt -- synthesis at `ss_125C_1v62`, `clock_period_ns 20`; P&R at
  `ss_125C_1v62`, `clock_period_ns 18` (the request's own period, the target
  `repair_timing` sizes against), `input_delay_ns 0`, `output_delay_ns 0`,
  seed 1, signals on Metal2–Metal4.
- **Graded constraint set**: the `sta-*` requests are Step A's except for the
  DEF and the top: 20 ns on `clk`, I/O delays 0, ideal clock, all 15 corners,
  no `false_path_from`. 15 of 15 corners `constrained` in every run.
- **Numbers**: [summary.md](summary.md) is generated from the committed
  reports by `../item5-stepa/summarize.py` (`--check` fails when stale) and
  is the authority for every figure quoted here.

## 1. The tile

[`rtl/stepb/lut4_slice_midreg.v`](../../rtl/stepb/lut4_slice_midreg.v) is the
Step A BEL with a register between the two levels of the LUT4 mux tree
(ADR-0007 Decision section 2.2): four 4:1 muxes on `in[1:0]` feed the
mid-level register, one 4:1 mux on the registered results feeds the output
register. The level-2 select (`in[3:2]`), the clock enable and the reset
cross the same register on the same edge, so the output register of clock
n+1 acts on the enable, reset and select that were on the slice when its
data was captured. [`rtl/stepb/logic_tile_routed_3stage.v`](../../rtl/stepb/logic_tile_routed_3stage.v)
is the Step A tile with that BEL: ports and the 158-bit `cfg` layout are the
stamped tile's. A BEL output reflects the tile inputs of three clocks
earlier; a path through d BELs is 3d clocks pad to pad; a feedback route
through `u_sm` closes a loop of three registers.

Synthesis (`reports/7tb/synth.json`, netlist `work/7tb/`, pinned by
`netlist_sha256`): 245 cells, 60 flip-flops (Step A: 249 and 28), 9878.40 um2
of cell area, **1896.65 um2 (+23.8 %) over Step A** -- the 32 mid-level
registers -- at 87.7 % of the committed core before any repair.

## 2. Physical results

| run | core (um2) | die (um2) | utilization | route DRC | antenna | unrouted | GR overflow |
|---|---:|---:|---:|---:|---:|---:|---:|
| `7tb-205x30` (205 x 30 sites) | 13500.5 (+19.9 %) | 15805.4 | 83.28 % | 0 | 0 | 0 | 0 |
| `7tb-190x27` (the committed core) | 11261.4 | 13368.8 | 97.5 % after CTS | see below | | | |

Detailed routing of `7tb-205x30` converged in 4 iterations (237 -> 0). **The
committed core does not hold the three-stage tile at this flow**: on
190 x 27 sites the synthesized tile is 87.7 % of the core, `repair_timing`
takes it to 94.0 % and CTS to 97.5 %, and detailed routing -- 1196
violations at its first iteration against 237 on the larger core -- was
still at 7 after 25 iterations when the run was stopped (section 6;
`reports/7tb-190x27/detailed-route-progress.txt`). The
205 x 30 core is the smallest round one whose pre-repair utilization
(73.2 %) stays under the Step A runs' post-repair figure (78.6 to 81.3 %);
it is chosen for the timing evidence, not proposed as a floorplan.

## 3. Timing at 20 ns, all 15 corners (`7tb-205x30`)

Full per-corner table with the baseline beside each figure:
[summary.md](summary.md). Worst setup slack in ns, LEF-only / SPEF:

| corner | 7-track stamped tile (`item5-24um`, SPEF `item5-24um-fullspef`) | 7-track Step A (`7t-190x27`) | **7-track Step B** |
|---|---:|---:|---:|
| `ss_125C_1v62` | -25.412 / -31.743 | -5.207 / -8.170 | **+0.467 / -0.854** |
| `ss_n40C_1v62` | -24.075 / -30.722 | -3.463 / -6.518 | **+1.139 / -0.338** |
| `tt_025C_1v80` | +2.361 / -0.562 | +9.747 / +8.638 | **+12.381 / +11.638** |
| corners passing setup (LEF / SPEF) | 13 / 12 of 15 | 13 / 13 of 15 | **15 / 13 of 15** |

Without parasitics the three-stage tile passes setup at every corner. With
the SPEF it fails at the two 1.62 V slow corners only, by -0.854 ns
(`ss_125C_1v62`, 20 endpoints, TNS -11.24 ns) and -0.338 ns (`ss_n40C_1v62`,
18 endpoints, TNS -2.74 ns); hold is positive at every corner (worst +0.0414 ns, the track
hop at `ff_n40C_5v50`, as on the stamped tile). Against Step A on the same
library the mid-level register recovers 7.3 ns of the 8.2 ns the LUT stage
was short at `ss_125C_1v62`.

**SPEF annotation.** `klt extract --parasitics --spef --def-net-names
--def-net-connections --def-pins` from the routed GDS annotates **431 of
431 design nets with 0 reader warnings**, after one recorded correction:
klt 0.9.2 spells a hierarchical *bus-bit* net as
`g_slice\[0\]\.u_slice/_04_\[0\]` (separator and every bracket escaped), a
spelling OpenSTA's SPEF reader resolves for scalar nets but not for bus
bits (STA-1650, "net … not found"; `2AMLogic/klayout-tools#11630`), and the
mid-level register's nets are all bus bits. On klt's own file the STA reported 431 of 431 annotated with
412 reader warnings and 47 unannotated drivers -- every net inside every
slice -- and -0.546 ns at `ss_125C_1v62`: optimistic by 0.31 ns.
[`rewrite-spef-names.py`](rewrite-spef-names.py) puts those names into the
DEF's spelling (textual, total, applied by the `spef` phase); both files
are committed with their hashes in `reports/7tb-205x30/spef-names.json`.
The seven unannotated drivers left are the floating clock-load cells
`clkload0..6/ZN`, whose outputs connect to no net (the Step A runs have
one), so `check_spef_annotation.py` still exits 1 on
`reports/7tb-205x30/annotation-check.json` with exactly those 30 failures
and no static one.

## 4. The worst path per stage

`../item5-stepb/anatomy.tcl` ([`anatomy.tcl`](anatomy.tcl)) splits the LUT
stage at the mid-level register, located by connectivity: the BEL output
register is the slice flip-flop whose output reaches `u_sm`, the other
eight of each slice are the mid-level register (24 input, 4 output, 32
mid-level flip-flops found). Worst setup slack in ns with the SPEF, LEF-only
in [summary.md](summary.md):

| stage | `ss_125C_1v62` | endpoints | `ss_n40C_1v62` | endpoints |
|---|---:|---:|---:|---:|
| input stage: port or cfg -> u_sm input mux -> input register | +5.534 | 0 | +6.285 | 0 |
| LUT stage 1: input register -> LUT4 level 1 -> mid-level register | **-0.738** | 16 | **-0.338** | 16 |
| LUT stage 1 from the LUT-init cfg ports | +9.042 | 0 | +9.012 | 0 |
| LUT stage 2: mid-level register -> LUT4 level 2, enable / reset -> BEL output register | **-0.854** | 4 | **-0.104** | 2 |
| output stage: BEL output register -> u_sm output mux -> port | +0.371 | 0 | +1.447 | 0 |
| track-to-track hop | +8.011 | 0 | +8.088 | 0 |

Every stage the mid-level register does not touch closes at both slow
corners, the output stage included (+0.371 ns on the larger core with the
18 ns repair period, against -0.655 ns in Step A). What remains is the
sequential overhead of two register-bounded stages at 1.62 V:

- `lut1`, worst `_08_ -> g_slice[2].u_slice/_17_`, arrival 16.748 ns: the
  input register's clock-to-Q (`dffq_2`) is **8.94 ns** and the level-1
  `mux4_2` on its select input 7.81 ns; the level-1 register's setup is the
  remaining 4.0 ns of the period.
- `lut2`, worst `g_slice[2].u_slice/_21_ -> g_slice[2].u_slice/_16_`,
  arrival 17.107 ns: the select register's clock-to-Q 7.22 ns, the level-2
  `mux4_2` 6.92 ns, then the enable / reset network in front of the output
  register (`clkinv_1`, `aoi211_1`) 2.97 ns, and that register's setup.

The clock-to-Q terms (7.2 to 8.9 ns) and the setup terms (3.7 to 4.0 ns) are
11 to 13 ns of the 20 ns period in each stage, as in Step A's LUT stage
(section 4 there): each stage's own logic is now 7 to 10 ns, inside the
ADR's 12 ns bound, and the two together still overrun by under 1 ns at
`ss_125C_1v62`.

## 5. Functional verification of the three-stage tile

`verification/stepb/` adapts the Step A bench to three clocks per BEL
([record](../../verification/stepb/records/stepb-3stage.result.json),
[transcript](../../verification/stepb/records/stepb-3stage.log)): **40 of
40 adapted runs pass** -- the 15 corpus cases, `top_io` and `top_reg`, the
15 corpus cases again with the Step A two-stage tile as the negative
control, and the four `regbel` cases twice more as the back-to-back
checks -- and **40 of 40 negative controls fail at simulation**: the
stamped unpipelined composition on every run; the two-stage Step A tile
(one clock short per BEL: caught by the new "outputs still previous after
two clocks" checks and by the back-to-back model); the three-stage BEL with
EN / SR left one cycle early (3371 failures on `regbel_a`, mostly the
back-to-back check); the three-stage BEL whose level-2 select is not
aligned with the registered level-1 results (2980 failures, back-to-back
data). What the bench changed against Step A: `settle` is 3d clocks, the
combinational oracles check the outputs after two clocks as well as one,
the registered oracles check q after the second clock, and the `regbel`
reference model is `q(n) = sr(n-3) ? 0 : en(n-3) ? f(in(n-3)) : q(n-1)`.
The ties and the dropped `reg_sel` flips are Step A's, unchanged.

## 6. Outcome

- **Step B was not reached through the gate**: the repaired Step A still
  fails the output stage by 0.341 ns on three ports at `ss_125C_1v62`
  (`item5-stepa` section 9).
- **Measured anyway, the mid-level register does what section 2.2 asks and
  leaves the tile within 0.9 ns of closure at 20 ns on 14 of 15 corners'
  terms**: with every net annotated, Step B passes LEF-only at 15 of 15
  corners and SPEF at 13 of 15, failing only the two LUT stages at the two
  1.62 V slow corners (-0.854 and -0.338 ns), with hold nonnegative
  everywhere. It needs a core 19.9 % larger than the committed one at this
  flow (the committed core does not route it: 97.5 % after CTS, detailed
  routing unconverged at 7 violations after 25 iterations when stopped).
- **What this supports in ADR-0007.** Section 2.2's premise holds in the
  measured sense -- splitting the LUT4 at a register bounds every stage's
  own logic under 12 ns -- but its precondition is not met as written
  (Step A's output stage), and its step alone does not close 20 ns: the
  remaining failure is single-stage 1.62 V sequential overhead (clock-to-Q
  7.2 to 8.9 ns and setup 3.7 to 4.0 ns per stage) plus one 7 ns `mux4`, the
  evidence section 4.1 asks for on this library, now committed for Step A
  (`item5-stepa`, output stage) and Step B (this record, both LUT stages).
  A corner-set proposal remains a new, operator-decided record; none is
  opened here.
- **Mapping and configuration implications if a three-stage tile were
  ever adopted**: three clocks of latency per BEL and 3d per pad-to-pad
  path; 32 more flip-flops per tile (60 against 28), no new `cfg` bits (the
  158-bit layout is the stamped one); the Step A consequences stand (EN
  tied high on combinational BELs, SR low without a registered BEL,
  `reg_sel` dead); the nextpnr / FABulous timing model would carry three
  register delays per BEL.
- **T1 item 5 stays `unmet`**; no adoption record is opened.

## 7. Limits

- One seed (1), one repair period (18 ns), one floorplan (205 x 30): the
  timing is one run, not an explored space; the committed-core run was
  stopped, not failed by the tool.
- The SPEF is klt's parasitic model with an ideal clock, every net
  annotated after the name rewrite of section 3; the seven floating
  clock-load drivers have no net to annotate.
- The bench settles each vector before it checks except in the `regbel`
  back-to-back parts; the two misalignment controls are exercised there
  only.

## 8. Reproducing

From the root of a checkout carrying these records (`run.sh` is Step A's;
`7tb` selects this tile):

```sh
tree=$(mktemp -d)
measurements/item5-stepa/run.sh "$tree" synth 7tb
measurements/item5-stepa/run.sh "$tree" par 7tb-205x30 205 30 PERIOD_NS=18
measurements/item5-stepa/run.sh "$tree" sta 7tb-205x30
measurements/item5-stepa/run.sh "$tree" spef 7tb-205x30     # extract, rewrite the names, 15 corners
for corner in ss_125C_1v62 ss_n40C_1v62 ff_n40C_5v50; do
  measurements/item5-stepa/run.sh "$tree" anatomy 7tb-205x30 "$corner"
  measurements/item5-stepa/run.sh "$tree" stages 7tb-205x30 "$corner"
done
measurements/item5-stepa/summarize.py
verification/stepb/run.sh
```
