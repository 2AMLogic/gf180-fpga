# ADR-0007: Proposed tile design change to pursue 20 ns timing closure across all 15 corners

- **Status**: Proposed — evaluation directed by the operator ruling of
  2026-12-02 (rjwalters, attended `/fleet:decide` round `20261201-r23`,
  question `r23-fpga27`, batch slate `r23-misc12`, option `a`: keep the 20 ns
  period and all 15 corners, record T1 item 5 as `unmet`, and open a decision
  record for a tile change, reserving a corner-set change only if evidence
  shows the tile cannot close). This record proposes a tile revision for
  evaluation; adopting a revised tile or revisiting the corner set requires a
  follow-up decision record backed by committed post-route measurements.
- **Date**: 2026-12-02
- **Related**: #27 (T1 item 5, [operator ruling](https://github.com/2AMLogic/gf180-fpga/issues/27#issuecomment-7356562064),
  [20 ns pre-registration](https://github.com/2AMLogic/gf180-fpga/issues/27#issuecomment-6661696040)),
  #160 (24 µm baseline STA), #161 (bounded timing iteration), #6 (T1 tracker),
  ADR-0001 (`spec/target-spec.md`), ADR-0002, ADR-0004, `manifests/gf180-fpga.signoff.json`,
  `measurements/item5-24um/setup-paths.md`,
  `measurements/item5-timing-iteration/findings.md`.

## Context

### 1. Committed 24 µm baseline and current signoff grade

The committed routed tile is the 24 µm-tapcell-pitch `logic_tile_routed`
stream on `gf180mcu_fd_sc_mcu7t5v0` / `gf180mcuD` (open_pdks
`f6eeac7dad085ffcc829ccfd721f7b4ce39edcf7`; `layout/logic_tile_routed.gds`
`sha256:ecf5be0a2415d1ef744c227c6086a36ff2009b7dfe76907a166f1eea2f56b662`,
`layout/logic_tile_routed.def`
`sha256:0b8fa71bfd1b285638a633ad422cfb8fa108dffc2a3f8604af86ac98529a388c`;
13,368.8 µm² die, 11,261.4 µm² core, 64.33 % post-route utilization, routing
ladder step 0 on Metal2–Metal4, DRC/LVS/antenna clean).

Before the first STA run, #27 pre-registered the spec row 5 fallback period
of **20 ns** on `clk` with `input_delay_ns: 0`, `output_delay_ns: 0`, ideal
clock, and all 15 shipped `gf180mcu_fd_sc_mcu7t5v0` corners, with no
`false_path_from` or other exclusion. Against the committed 24 µm stream
(issue #160, `klt 0.9.0`, OpenROAD `26Q4-1310-g98c6045c72`), both graded STA
runs constrain all 15 corners (`timing_status: "constrained"`) and pass hold
at every corner, pass setup at 13 of 15 corners (tightest passing corner
`tt_025C_1v80`), and fail setup at the two 1.62 V slow corners:

| Run | Report | Constrained | Min hold slack (corner) | `tt_025C_1v80` WNS | `ss_125C_1v62` WNS / TNS (viol.) | `ss_n40C_1v62` WNS / TNS (viol.) |
|---|---|---:|---:|---:|---:|---:|
| LEF-only | `measurements/item5-24um/sta-lef-only.report.json` | 15 / 15 | `+0.03117 ns` (`ff_n40C_5v50`) | `+2.36114 ns` | **`-25.4122 ns`** / `-465.406 ns` (20) | **`-24.0752 ns`** / `-439.376 ns` (20) |
| SPEF | `measurements/item5-24um/sta-spef.report.json` | 15 / 15 | `+0.03971 ns` (`ff_n40C_5v50`) | `+2.11697 ns` | **`-25.9176 ns`** / `-468.886 ns` (20) | **`-24.5025 ns`** / `-442.318 ns` (20) |

Hold slack at the two setup-failing corners is positive in both runs
(`+0.33398 ns` LEF / `+0.4179 ns` SPEF at `ss_125C_1v62`; `+0.25407 ns` LEF /
`+0.32408 ns` SPEF at `ss_n40C_1v62`). SPEF annotation covers **333 of 369
design nets** (36 slice-internal hierarchical nets unannotated, 1037 reader
warnings), so the SPEF numbers are a lower bound on parasitic impact.

In `manifests/gf180-fpga.signoff.json` (`klt 0.9.2`, T1 state: 7 met / 1 not
applicable / 3 unmet), T1 item 5 (*Full corner verification vs a ratified
spec*) grades **`unmet`** with reason **`check_failed`**, citing
`measurements/item5-24um/sta-lef-only.report.json` and
`measurements/item5-24um/sta-spef.report.json` (both `unmet` /
`check_failed`). On the functional leg, PR #63 delivered passing
`klt functional-verification` reports for the six plusarg-free stamped
benches (`measurements/item5/func/`), and all 23 stamped bench runs pass in
`measurements/item5/functional-item9.result.json` (the remaining 17 bitstream
runs require plusargs; `klt functional-verification` plusarg support is
tracked upstream at `2AMLogic/klayout-tools#5006`).

### 2. Measured limiting path and why configuration exclusions do not fix it

The per-stage anatomy at `ss_125C_1v62`
(`measurements/item5-timing-iteration/findings.md` §1;
`measurements/item5-timing-iteration/reports/anatomy/worst-setup-path-ss125-spef.txt`)
shows a 7-level combinational chain spanning the entire tile with no
intervening register:

| Stage | Pin | Cell (drive) | Stage delay, LEF (ns) | Cumulative (ns) | Role in RTL |
|---:|---|---|---:|---:|---|
| 1 | `u_sm/_248_/Z` | `mux4_1` | 10.814 | 10.814 | Switch-matrix 4:1 input mux (`LC_I0`, select `cfg[133:132]`) |
| 2 | `g_slice[2].u_slice/_08_/Z` | `mux4_1` | 9.567 | 20.382 | LUT4 16:1 mux tree, level 1 (`lut_init[in]`) |
| 3 | `g_slice[2].u_slice/_12_/Z` | `mux4_2` | 8.157 | 28.539 | LUT4 16:1 mux tree, level 2 (`lut_out`) |
| 4 | `g_slice[2].u_slice/_13_/Z` | `mux2_2` | 5.454 | 33.993 | `reg_sel ? ff_q : lut_out` combinational bypass mux |
| 5 | `u_sm/_229_/Z` | `mux4_1` | 7.906 | 41.899 | Switch-matrix 7:1 output mux, stage 1 |
| 6 | `u_sm/_230_/ZN` | `nor2_1` | 2.356 | 44.255 | Switch-matrix 7:1 output mux, stage 2 |
| 7 | `u_sm/_231_/ZN` | `aoi21_1` | 1.157 / 1.663 | 45.412 / 45.918 | Switch-matrix 7:1 output mux, final stage (`n_out[0]` / `w_out[3]`) |

Three measured facts establish the root cause:

1. **Cell delay at 1.62 V dominates**: the four `mux4` cells account for
   36.44 ns (**79 %**) of the 45.92 ns SPEF arrival (80 % of 45.41 ns LEF).
   Routed parasitics add only ~0.51 ns (~1.1 %) on this path. Every stage uses
   minimum or near-minimum drive (`_1`, two `_2` cells), and all 20
   setup-violating endpoints form a uniform 45.32–45.92 ns wall rather than
   one outlier.
2. **Excluding configuration inputs does not close timing**: the non-`cfg`
   diagnostic runs (`measurements/item5-24um/sta-noncfg-{lef-only,spef}.report.json`,
   which apply `constraints.false_path_from` to all 158 `cfg[*]` inputs and
   are never cited by the signoff manifest) still fail both corners through
   the same 7-level structure from a data input:
   - `ss_125C_1v62`: `s_in[0]` → `n_out[0]` **`-24.8343 ns`** LEF
     (path `-24.83433 ns`); `s_in[0]` → `w_out[3]` **`-25.3397 ns`** SPEF
     (path `-25.33971 ns`), 20 violations.
   - `ss_n40C_1v62`: `s_in[0]` → `n_out[0]` **`-23.6200 ns`** LEF
     (path `-23.62001 ns`); `s_in[0]` → `w_out[3]` **`-24.0474 ns`** SPEF
     (path `-24.04738 ns`), 20 violations.
   Thus, false-pathing or locally registering `cfg[157:0]` alone leaves the
   datapath ~24–25 ns negative.
3. **Six bounded flow/library variants do not close timing**: issue #161
   (`measurements/item5-timing-iteration/findings.md` §2–§4, `klt 0.9.0`,
   control `v0` bit-identical to the 24 µm baseline at all 15 corners, core
   fixed at 11,261.4 µm², 0 route DRC and hold ≥ `+0.028 ns` everywhere)
   tested every flow and library knob exposed by the repo's requests:

| Variant | Single change from baseline (`v0`) | Util (%) | `ss_125C_1v62` WNS (ns) | `ss_n40C_1v62` WNS (ns) | Finding |
|---|---|---:|---:|---:|---|
| `v0` | Committed baseline (control) | 64.33 | `-25.412` LEF (`-25.918` SPEF) | `-24.075` LEF (`-24.503` SPEF) | Bit-identical to #160 across all 15 corners |
| `v1` | Synthesis at `ss_125C_1v62`, `clock_period_ns: 20` (ABC `-D 20000`) | 62.42 | `-25.067` LEF | `-23.894` LEF | `+0.35 ns` gain; ABC wireload-free slice estimate already 21.4 ns |
| `v2` | P&R at `ss_125C_1v62` on committed netlist (no I/O delays) | 64.33 | `-25.412` LEF | `-24.075` LEF | Bit-identical: in-flow STA saw `+3.60 ns` (`+3.08 ns` in corner table) / TNS 0; `repair_timing` idled |
| `v3` | `v1` + `v2` | 62.42 | `-25.067` LEF | `-23.894` LEF | Repair still idle without I/O delays |
| `v4` | `v2` + `input_delay_ns: 0`, `output_delay_ns: 0` in P&R | 68.13 | `-22.506` LEF | `-21.961` LEF | In-flow `-25.12 ns` / TNS `-454.9`; repair recovers ~2.91 ns |
| `v5` | `v3` + same I/O delays in P&R | 65.65 | `-22.390` LEF | `-21.797` LEF | ~3.02 ns total recovery |
| `v6` | 9-track library `gf180mcu_fd_sc_mcu9t5v0` (library swap only) | 78.37 | **`-19.852`** LEF (**`-20.029`** SPEF) | **`-18.153`** LEF (**`-18.305`** SPEF) | Best of six (~5.56 ns LEF gain), still ~20 ns short; hold ≥ `+0.034 ns` SPEF |

Compressing a 45.9 ns unpipelined path into 20 ns requires a ~2.3× speedup
that no single synthesis, P&R, or library knob on the fixed 7-level topology
can deliver.

### 3. Operator ruling in force

On 2026-12-02, the operator ruled option `a` on #27: keep the pre-registered
20 ns clock period and all 15 shipped corners, keep T1 item 5 graded `unmet`,
do not relax any ratified spec row, and open this decision record for a tile
design change aimed at closing timing — treating a corner-set change as a
fallback only if evidence demonstrates that the tile cannot close.

## Decision

### 1. Keep the ratified spec and current grade unchanged

- `spec/target-spec.md` is not modified. The pre-registered **20 ns** clock
  period (spec row 5), **all 15 shipped corners** (spec rows 2 and 6), and
  the current item 5 grade (**`unmet`** / **`check_failed`** in
  `manifests/gf180-fpga.signoff.json`) remain in force.
- Vendored sources under `rtl/common/` and `verification/common/` (and
  `reuse.lock.json`) remain unmodified during evaluation. Any revised tile
  RTL is developed as a separate gf180mcu-owned revision outside
  `rtl/common/` (subject to `verification/lint_rtl.sh` per ADR-0002).

### 2. Proposed tile design change for evaluation

To attack the measured 7-level, 45.9 ns combinational chain (both `cfg` and
`s_in` paths), evaluate a **pipelined gf180mcu tile revision** paired with
slow-corner, I/O-constrained synthesis and P&R, executed in two bounded steps:

1. **Break the full-tile combinational chain at both switch-matrix / BEL
   boundaries (Step A — 2-stage tile)**:
   - **Register the slice inputs between `u_sm` and `lut4_slice`**: insert a
     pipeline register stage on `lut_in[15:0]` (and align `bel_en[3:0]` /
     `bel_sr[3:0]` to the same cycle) between the input switch matrix and the
     four `lut4_slice` instances. This terminates Stage 1 (`u_sm` 4:1 input
     mux, **10.814 ns** baseline) at a flip-flop rather than cascading it
     into the LUT4 mux tree, capping both `cfg[132]` and `s_in[0]` input
     paths well inside 20 ns.
   - **Make the slice output register (`ff_q`) mandatory on `bel_o[3:0]`**:
     remove the single-cycle combinational bypass (`assign out = reg_sel ?
     ff_q : lut_out;` in `lut4_slice`), eliminating Stage 4 (`mux2_2`,
     **5.454 ns** baseline) and isolating Stages 5–7 (`u_sm` 7:1 output mux,
     **11.925 ns** baseline) into a dedicated `ff_q → u_sm → tile output`
     cycle. Track-to-track switch-matrix hops (`in → u_sm 7:1 mux → out`)
     already span only Stages 5–7 (~11.9 ns baseline) and remain
     single-cycle.
   - **Apply the `v5` flow fix in synthesis and P&R**: target `ss_125C_1v62`
     at `clock_period_ns: 20` during synthesis and carry `input_delay_ns: 0`,
     `output_delay_ns: 0` in the P&R request so `repair_timing` sees all
     `output_setup` and internal FF paths and upsizes minimum-drive `_1`
     cells instead of idling at TNS 0 (as measured in `v2` vs `v4`/`v5`).
   - **Library progression inside Step A**: evaluate first on the target
     7-track library (`gf180mcu_fd_sc_mcu7t5v0`). Because Stages 2–3 alone
     (`mux4_1` 9.567 ns + `mux4_2` 8.157 ns = **17.724 ns** baseline) leave
     thin margin for `dffq` clk-to-Q, CE/SR gating, and setup at
     `ss_125C_1v62`, if 7-track Step A fails setup inside the isolated LUT4
     stage, evaluate Step A on the 9-track library
     (`gf180mcu_fd_sc_mcu9t5v0`, which cut baseline delay by ~13 % in `v6`;
     using the row 1 fallback for timing rather than routing congestion is
     authorized for evaluation here and would be ratified in the adoption ADR
     if it closes).
2. **Split the 16:1 LUT4 mux tree across an internal pipeline register (Step
   B — 3-stage tile, conditional on Step A failing in the LUT4 stage)**:
   - If Step A closes the input-SM and output-SM stages at 20 ns but the
     isolated 2-level `mux4` LUT4 stage still fails setup at `ss_125C_1v62`
     (on 7-track or 9-track), insert a pipeline register between LUT4 level 1
     (`4 × mux4`, **9.567 ns** baseline) and LUT4 level 2 (`1 × mux4`,
     **8.157 ns** baseline), bounding every stage in the tile to ≤ 12 ns of
     baseline combinational delay.
3. **Configuration inputs (`cfg[157:0]`)**:
   - Graded STA runs continue to time all `cfg[*]` inputs with no
     `false_path_from` exclusion. The sequential boundaries above bound `cfg`
     paths through `u_sm` and `lut4_slice` identically to data paths. Adding
     tile-local configuration registers (`cfg_q[157:0]`) may be evaluated as
     a companion step if `cfg → LUT4` setup or fabric-level loading requires
     it, but per `#160`'s non-`cfg` diagnostic it is never a substitute for
     shortening the data path.

**Proposal versus demonstrated closure.** This record **only proposes and
scopes the tile revision above for evaluation — it does NOT demonstrate or
claim timing closure.** No revised RTL has been implemented, synthesized,
placed, routed, extracted, timed, or bitstream-tested. All stage budgets
cited above are derived from the committed 24 µm baseline anatomy, not
post-route measurements of a revised tile.

### 3. What establishes closure on the revised tile

The revised tile establishes closure — and warrants a follow-up ADR adopting
it and updating `manifests/gf180-fpga.json` — only when **all** of the
following committed, reproducible records exist on the same provenance-pinned
routed stream:

1. **Unchanged pre-registered timing constraints**: `clock_port: clk`,
   `clock_period_ns: 20`, `input_delay_ns: 0`, `output_delay_ns: 0`, ideal
   clock, **all 15 shipped corners** of the chosen library, and **no
   `false_path_from` or corner exclusions**.
2. **Both graded `klt sta` runs pass all 15 corners**: LEF-only and
   SPEF-annotated (`klt extract --parasitics --spef` from the revised routed
   GDS) each report **15/15 corners `timing_status: "constrained"`**, worst
   setup slack ≥ `0 ns` (0 setup violations, 0 setup TNS), and worst hold
   slack ≥ `0 ns` (0 hold violations, 0 hold TNS). SPEF net-annotation
   completeness must be explicitly reported (and the 36-net slice-hierarchy
   naming mismatch tracked/resolved or bounded so partial annotation is never
   mistaken for full parasitic coverage).
3. **Physical and signoff cleanliness**: reproducible P&R closing with 0
   global-route overflow, 0 unrouted nets, 0 detailed-route DRC, 0 antenna,
   aspect ratio in `1:2`–`2:1`, area/utilization/metal-layer budget recorded
   per spec rows 1, 3, and 4; `klt drc` clean (coverage gaps disclosed, T1
   item 3); `klt lvs` clean (T1 item 4); and 2×2 seam abutment verified.
4. **Functional verification matching the revised tile**: bitstream-level
   tests (with negative controls) and `klt functional-verification` reports
   updated for the revised tile's registered/pipelined cycle semantics, plus
   an adoption ADR documenting the divergence from `sky130-fpga` (and any
   FABulous/nextpnr mapping impact) before `klt signoff` grades item 5
   `met`.

### 4. Conditional fallback: evidence required to revisit the corner set

All 15 shipped corners remain in force. Narrowing the corner set (for
example, restricting the timing claim to the 3.3 V and 5.0 V supply flavours
and excluding the 1.8 V-flavour `ss_*_1v62` corners where the 5 V-rated
devices run near threshold) is **not** approved by this record and may be
proposed in a new, operator-decided ADR **only if** committed measurement
records from the evaluation above demonstrate at least one of:

1. **Failure to close 20 ns across the full evaluation sequence**: committed
   synthesis, P&R, extraction, and 15-corner STA reports for both Step A
   (7-track and 9-track) and Step B (mid-LUT4 pipeline) show that `ss_125C_1v62`
   or `ss_n40C_1v62` still violates setup (or cannot close setup without
   introducing unresolvable hold violations at fast 5.5 V corners such as
   `ff_n40C_5v50`), with per-stage timing evidence attributing the failure to
   single-stage 1.62 V cell + sequential overhead.
2. **Physical or architectural infeasibility under the ratified scope**:
   committed records show that closing 20 ns at `ss_*_1v62` either (a) fails
   to route DRC/LVS/abutment-clean after exhausting the spec's routing-closure
   ladder (steps 1–3: lower utilization, Metal5 signals, 9-track library), or
   (b) requires pipeline depth or tile area that breaks the ratified 2×2–4×4
   demonstration fabric's bitstream/mapping viability — documented by
   committed run artifacts rather than estimates.

Any future corner-set proposal must cite those committed failure records and
explicitly amend spec row 2 (*Supply flavour*) and row 6 (*Corners*), which
currently bind the timing claim across all 15 shipped corners regardless of
nominal supply flavour.

## Alternatives considered

- **Relax the pre-registered 20 ns period (e.g., to ≥ 50 ns)**: rejected by
  the 2026-12-02 operator ruling (option `a`). Changing the period after
  seeing failures violates spec row 5's anti-tuning rule.
- **Drop `ss_125C_1v62` and `ss_n40C_1v62` from the corner set now**:
  rejected by the operator ruling. Although 5 V-rated devices operating at
  1.62 V are the physical source of the 8–11 ns `mux4` delays, the ruling
  requires testing a tile design change before relaxing any corner row.
- **False-path or register `cfg[157:0]` only**: rejected as a standalone fix.
  The `#160` diagnostic (`measurements/item5-24um/sta-noncfg-spef.report.json`)
  already proves that excluding all 158 `cfg` inputs still leaves `s_in[0]` →
  `w_out[3]` at `-25.3397 ns` SPEF at `ss_125C_1v62` and `-24.0474 ns` at
  `ss_n40C_1v62`.
- **Flow/library-only optimization without pipelining (combining `v5` + `v6`
  and manual combinational `mux4` decomposition on the unpipelined tile)**:
  rejected as the primary proposal. Even ABC's wireload-free estimate of the
  slice alone at `ss_125C_1v62` is 21.4 ns (`findings.md` §4), and the best
  single-knob variant (`v6`) remains `-20.029 ns` SPEF short; without
  breaking the 7-level combinational chain, closing ~25.9 ns on a 45.9 ns
  path is not credibly reachable.

## Consequences

- **No immediate change to spec, RTL, layout, or signoff**: `spec/target-spec.md`,
  `rtl/common/`, `reuse.lock.json`, `layout/`, and
  `manifests/gf180-fpga.signoff.json` are untouched; T1 item 5 remains
  `unmet` / `check_failed` until a revised tile closes and is adopted.
- **Architectural divergence if adopted**: pipelining the tile changes
  cycle-level behavior from the inherited combinational/optionally-registered
  `sky130-fpga` tile (removing single-cycle combinational LUT passthrough and
  adding 1–2 cycles of latency per tile BEL). Adopting the revised tile will
  therefore require updating the gf180mcu tile's FABulous/nextpnr timing and
  bitstream-level verification harness (and keeping `rtl/common/` /
  `verification/common/` untouched or explicitly amending the vendoring
  boundary in the adoption ADR).
- **Area, utilization, and routing trade**: adding input-stage (and possibly
  mid-LUT4) flip-flops plus upsized cells or 9-track height increases tile
  area and clock-tree load; floorplan area (spec row 4, no µm² ceiling
  ratified) and the routing-closure ladder will be measured and reported
  honestly on the revised stream.
- **Downstream work**: follow-up implementation of Step A/B evaluation is
  scoped outside #27. Post-layout verification (#28, #162) and
  characterization (#29) remain separate issues tracked under #6.

## Known limits

- All stage delays cited in Decision §2 are from the committed 24 µm baseline
  anatomy (`v0`), not measurements of a pipelined tile; `dffq` clk-to-Q,
  setup, clock-tree skew, and hold-fixing buffers on the revised tile (where
  minimum hold at `ff_n40C_5v50` is already `+0.031 ns` LEF / `+0.040 ns`
  SPEF) are unmeasured until Step A is routed and timed.
- Baseline SPEF annotation is partial (333/369 design nets); parasitic delay
  on the 36 unannotated slice-internal nets is not yet captured and may
  increase the isolated LUT4 stage delay when resolved.
- The 24 µm baseline and `v1`–`v6` variants all used a single P&R seed
  (`seed: 1`) at one explicit floorplan (11,261.4 µm² core); congestion and
  area scaling of the larger pipelined tile are unknown until routed.
