# Routed GF180 FPGA tile characterization

At the pre-registered 20 ns clock, `logic_tile_routed` passes setup at 12 of 15 corners with extracted parasitics (13 of 15 LEF-only) and hold at all 15 in both graded runs. The binding corner is `ss_125C_1v62`, with −31.7431 ns setup slack using extracted parasitics. The tile passes its scoped physical checks. A 2×2 demonstration fabric is assembled, clean on the curated DRC deck and passing an RTL-level bitstream assembly bench; its LVS and PDK-native DRC are open. [LEF-only STA][lef] · [SPEF STA][spef] · [Fabric DRC][fdrc] · [Assembly bench][fbench]

## Ratified spec rows

The IDs follow the [spec manifest](../manifests/spec.json). Criteria and fallback conditions come from the [ratified target spec](../spec/target-spec.md).

| ID | Criterion | Observed result and verdict | Evidence |
| --- | --- | --- | --- |
| `arch-logic-tile` | Four LUT4s, each with one output FF, no carry | **Met** for target and fallback. Four slices each select combinational or registered output. The carry-chain stretch requires a future spec revision. | [Composed tile][tile] · [Slice RTL](../rtl/common/rtl/lut4_slice.v) · [Routed-tile RTL bench](item5/func/logic_tile_routed.report.json) |
| `arch-routing` | Four general-purpose tracks per edge and a FABulous-style switch matrix | **Met** for target and fallback. Each N/E/S/W edge has four inputs and four outputs connected through the stamped switch matrix. | [Tile ports][tile] · [Switch matrix](../rtl/common/rtl/logic_tile_switch_matrix.v) · [Matrix bench](item5/func/switch_matrix.report.json) |
| `arch-bitstream` | Open, documented, FABulous-generated bitstream | **Met for the single-tile harness** (target and fallback). Its map assigns 68 BEL bits and 90 routing bits. The blinky flow checks its frame stream against FABulous `bit_gen`. All 17 stamped bitstream cases pass at RTL. | [Harness format][format] · [Fixtures and map](../verification/common/bitstream/) · [Blinky record](../flow/records/blinky.json) · [RTL bench results](item5/functional-item9.result.json) |
| `1` | One cell library throughout the tile, target 7-track, fallback 9-track if routing fails | **Target met** on `gf180mcu_fd_sc_mcu7t5v0`, site `GF018hv5v_mcu_sc7`. Routing closed at step 0, so the 9-track fallback was unnecessary. | [P&R request][request] · [Routed DEF][def] · [P&R result][par] |
| `2` | Target 5.0 V nominal, fallback 3.3 V nominal, timing across all shipped supplies | **Target met** at nominal `tt_025C_5v00`. The two STA runs also exercised the 1.8 V and 3.3 V flavours. | [P&R request][request] · [LEF-only STA][lef] · [SPEF STA][spef] |
| `3` | Five-metal `gf180mcuD`, switch-matrix signals on Metal2–Metal4 | **Target met** at step 0. Metal1 serves cell pin access and rails. Metal5 carries power. The Metal5 signal fallback was unnecessary. The four-metal `gf180mcuB` stretch has no closing P&R record. | [Layer usage][par] · [Routed DEF][def] · [Routing-closure issue](https://github.com/2AMLogic/gf180-fpga/issues/22) |
| `4` | Abutting rectangle, die aspect 1:2 to 2:1, report area, utilization and congestion | **Target met** at 1.03:1, 13,368.8 µm² die, 11,261.4 µm² core and 64.3275% utilization. Both seam directions align. Zero global overflow at the initial floorplan, so the lower-utilization fallback was unnecessary. The spec sets no area ceiling. | [P&R result][par] · [Seams][seams] |
| `5` | Zero setup and hold violations and zero total negative slack (TNS) at every shipped corner in both parasitic modes | **Target and fallback unmet** at 20 ns. Setup fails at `ss_125C_1v62` and `ss_n40C_1v62` in both modes, and also at `tt_025C_1v80` with extracted parasitics. Hold passes throughout. The Fmax stretch is **unclaimed** because there is no period-bisection record. | [Clock registration][clock] · [LEF-only STA][lef] · [SPEF STA][spef] · [Timing decision][adr] |
| `6` | Cover all 15 shipped Liberty corners of the chosen library | **Coverage met**. Both runs report constrained timing for all 15. The individual results appear below. | [LEF-only STA][lef] · [SPEF STA][spef] |
| `7` | A 2×2 demonstration fabric (fallback), up to 4×4 of the same qualified tile (target) | **2×2 assembled**, within the scope below. Four placements of the routed tile; all 32 seam pin pairs connect with no unexpected conductor. The bitstream assembly bench passes (288 checks) and its negative control fails. That bench runs at RTL with hand-composed configuration: no FABulous- or nextpnr-generated assembly bitstream and no gate-level or timed run of the assembly exists. No larger fabric is assembled. | [Fabric record][fabrec] · [Assembly bench][fbench] · [Bench scope](../layout/README.md#bitstream-evidence-on-the-assembly) |
| `8` | Tile DRC/LVS clean (fallback), tile and fabric DRC/LVS clean without congestion overrides plus ERC and antenna reporting (target), SDF gate-level replay (stretch) | **Fallback met** within the deck and LVS scope below. **Target not yet met**: the assembled fabric is DRC clean on the curated deck and supply ERC clean with four islands per supply, but its [LVS](../layout/README.md#fabric-lvs-spec-row-8-issue-352) is `mismatch` against the RTL as written because the layout routes no common clock (`match` with the clock split per tile), and the [PDK-native DRC](../layout/README.md#pdk-native-drc-issue-353-8-findings-on-each-stream) is not clean on either stream. **Stretch failed** at the binding corner, with 17 timed failures and 17 passing zero-delay controls. | [Tile DRC][drc] · [Fabric DRC][fdrc] · [Tile LVS][lvs] · [ERC][erc] · [P&R and antenna][par] · [SDF case results][sdf] |

## Layout and physical checks

All corners use **one fixed layout** with a **24 µm tapcell pitch**. Extraction binds to the GDS and both graded STA reports bind to the DEF. [P&R request][request] · [Extraction][extract] · [LEF-only STA][lef] · [SPEF STA][spef]

| Committed input | SHA-256 |
| --- | --- |
| [Routed GDS](../layout/logic_tile_routed.gds) | `ecf5be0a2415d1ef744c227c6086a36ff2009b7dfe76907a166f1eea2f56b662` |
| [Routed DEF][def] | `0b8fa71bfd1b285638a633ad422cfb8fa108dffc2a3f8604af86ac98529a388c` |

The GDS row names the stream as measured, at a 0.0005 µm database unit. Since
2026-12-25 (#358) the file at that path is the same layout at the PDK's
0.001 µm unit, `ef7d3a2ba8718cb1f962f9182203aecdf88326e562921d1c62f103d89949dab8`;
no measurement on this page was re-run on it.

- **Floorplan and routing.** Die 117.60 × 113.68 µm, core 106.40 × 105.84 µm. OpenROAD reached detailed route on `gf180mcuD` at ladder step 0 with congestion overrides disabled. Global routing recorded 367 routed nets, zero horizontal or vertical overflow and layer usage of 0% on Metal1, 44.36% on Metal2, 35.28% on Metal3 and 3.20% on Metal4. The final route had zero unrouted nets, zero route DRC violations and zero antenna violations. [Floorplan][request] · [P&R result][par]
- **Abutment.** Each of the N/S and E/W seams had 8 of 8 aligned signal pins, zero missing partners and zero misalignments. The test placed a neighbour at one tile pitch in each direction. On the assembled 2×2 fabric, a connectivity scan of the written stream passes all 32 seam pairs with zero unexpected conductors, and the curated DRC deck reports zero violations. The fabric has no common clock or supply routing: its LVS is `mismatch` against the RTL as written and `match` with the clock split per tile, and supply ERC is `clean` with four islands per supply. [Seam report][seams] · [Fabric record][fabrec] · [Fabric DRC][fdrc] · [Fabric LVS and ERC](../layout/README.md#fabric-lvs-spec-row-8-issue-352)
- **DRC.** The curated `gf180mcu` deck on `gf180mcuD` found zero violations without waivers. It checked 72 rules, classified 54 skipped rules as inapplicable (52 with no applicable geometry and two with an empty checked region), and lists 210 unmodeled rules. Its scope covers Nwell, Comp, Poly2, Nplus, Pplus, Contact, Metaln, Vian, MetalTop, MIM Option B, the DRC_BJT mark layer, Bond Pad, EF, ESD, GR, MDN, MDP, OFFGRID and SB. Drawn layers without rules were `0/0`, `21/10`, `34/10`, `36/10`, `42/10`, `63/63`, `81/10` and `204/10`. The report enumerates all skipped IDs in `coverage.rules_skipped` with their reasons in `coverage.inapplicable`. The PDK-native deck is not clean: it reports seven density rules and the database-unit rule on the tile and the fabric ([native record](../layout/README.md#pdk-native-drc-issue-353-8-findings-on-each-stream)). [DRC record][drc] · [Deck coverage](../layout/README.md#drc-t1-item-3-issue-23-clean-on-the-curated-deck) · [Tile DRC issue](https://github.com/2AMLogic/gf180-fpga/issues/23)
- **LVS.** The routed GDS matches the as-built gate netlist with zero errors. Standard cells are pin-only black boxes. The comparison checks cell-level wiring, including power-pin connectivity across 654 instances. [LVS record][lvs] · [As-built reference](../layout/logic_tile_routed_routed.v)
- **ERC.** The VDD/VSS conductor and tie checks report clean with zero findings. Each rail has one matched island. N-well ties use drawn geometry. Substrate ties use 14 asserted regions covering the strips between wells. Substrate continuity lies outside the ERC model. [ERC record][erc] · [Supply and tie specification](../layout/records/erc-supply-spec.json)

## Timing and estimated power by corner

Both graded `klt sta` runs time the routed composed tile, including the switch matrix. The LEF-only run used klt 0.9.0 and OpenROAD `26Q4-1310-g98c6045c72`; the SPEF run used klt 0.9.2 and OpenROAD `26Q3-1510-g6cb3f2b704`. Both tested **20 ns** on ideal `clk`, with zero input/output delays and all configuration paths included. The SPEF run annotated **369 of 369 design nets** with zero reader warnings and no unannotated or partially unannotated driver. [Clock registration][clock] · [LEF-only request](item5-24um/sta-lef-only.request.json) · [SPEF request](item5-24um-fullspef/sta-spef.request.json) · [Extraction][extract] · [SPEF STA][spef]

Setup and hold are worst slacks at the tested clock. Positive slacks pass. Every passing check has zero violations and zero TNS. The two `ss` 1.62 V corners have 20 setup violations each in both modes; `tt_025C_1v80` with SPEF has 16. The **derived period** is `20 ns − worst setup slack`. OpenSTA's reported `fmax_mhz` estimates the corresponding frequency in the OpenROAD run. Only the 20 ns period was tested. [LEF-only STA][lef] · [SPEF STA][spef]

Power is OpenROAD/OpenSTA's `estimated_power_mw` at that clock. Both modes use `power_basis.activity_source = engine_default`. The LEF-only mode uses `power_basis.parasitics = estimate_only` and the extracted mode uses `spef_annotated`. The spec sets no power threshold. [LEF-only STA][lef] · [SPEF STA][spef]

| Corner | Mode | Setup slack (ns) | Hold slack (ns) | Derived period (ns) | Fmax estimate (MHz) | Estimated power (mW) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `ff_125C_1v98` | LEF-only | +9.91683 | +0.10711 | 10.08317 | 99.1752 | 0.1428 |
| `ff_125C_1v98` | SPEF | +7.93882 | +0.13357 | 12.06118 | 82.9106 | 0.2122 |
| `ff_125C_3v60` | LEF-only | +14.8676 | +0.06248 | 5.1324 | 194.842 | 0.5162 |
| `ff_125C_3v60` | SPEF | +13.7266 | +0.078 | 6.2734 | 159.403 | 0.7751 |
| `ff_125C_5v50` | LEF-only | +16.2839 | +0.04891 | 3.7161 | 269.096 | 1.2717 |
| `ff_125C_5v50` | SPEF | +15.3837 | +0.06136 | 4.6163 | 216.625 | 1.9275 |
| `ff_n40C_1v98` | LEF-only | +12.3017 | +0.07248 | 7.6983 | 129.898 | 0.1288 |
| `ff_n40C_1v98` | SPEF | +10.7861 | +0.09132 | 9.2139 | 108.531 | 0.192 |
| `ff_n40C_3v60` | LEF-only | +16.4404 | +0.04028 | 3.5596 | 280.929 | 0.477 |
| `ff_n40C_3v60` | SPEF | +15.6382 | +0.05101 | 4.3618 | 229.262 | 0.7181 |
| `ff_n40C_5v50` | LEF-only | +17.3784 | +0.03117 | 2.6216 | 381.451 | 1.1968 |
| `ff_n40C_5v50` | SPEF | +16.7369 | +0.03971 | 3.2631 | 306.455 | 1.8214 |
| `ss_125C_1v62` | LEF-only | **-25.4122 (fail)** | +0.33398 | 45.4122 | 22.0205 | 0.0789 |
| `ss_125C_1v62` | SPEF | **-31.7431 (fail)** | +0.4179 | 51.7431 | 19.3263 | 0.1161 |
| `ss_125C_3v00` | LEF-only | +6.86304 | +0.13445 | 13.13696 | 76.1211 | 0.3294 |
| `ss_125C_3v00` | SPEF | +4.24999 | +0.16847 | 15.75001 | 63.492 | 0.4881 |
| `ss_125C_4v50` | LEF-only | +11.8391 | +0.09278 | 8.1609 | 122.536 | 0.7877 |
| `ss_125C_4v50` | SPEF | +10.0545 | +0.11711 | 9.9455 | 100.548 | 1.1747 |
| `ss_n40C_1v62` | LEF-only | **-24.0752 (fail)** | +0.25407 | 44.0752 | 22.6885 | 0.0816 |
| `ss_n40C_1v62` | SPEF | **-30.7217 (fail)** | +0.32408 | 50.7217 | 19.7154 | 0.1211 |
| `ss_n40C_3v00` | LEF-only | +10.6819 | +0.08924 | 9.3181 | 107.318 | 0.3076 |
| `ss_n40C_3v00` | SPEF | +8.77906 | +0.11347 | 11.22094 | 89.1191 | 0.4568 |
| `ss_n40C_4v50` | LEF-only | +14.3187 | +0.06206 | 5.6813 | 176.015 | 0.7444 |
| `ss_n40C_4v50` | SPEF | +13.0159 | +0.07878 | 6.9841 | 143.183 | 1.113 |
| `tt_025C_1v80` | LEF-only | +2.36114 | +0.14372 | 17.63886 | 56.693 | 0.1059 |
| `tt_025C_1v80` | SPEF | **-0.56155 (fail)** | +0.18078 | 20.56155 | 48.6345 | 0.1573 |
| `tt_025C_3v30` | LEF-only | +13.6586 | +0.0682 | 6.3414 | 157.693 | 0.3934 |
| `tt_025C_3v30` | SPEF | +12.2978 | +0.08627 | 7.7022 | 129.832 | 0.5878 |
| `tt_025C_5v00` | LEF-only | +15.7233 | +0.05038 | 4.2767 | 233.824 | 0.9671 |
| `tt_025C_5v00` | SPEF | +14.7202 | +0.06357 | 5.2798 | 189.402 | 1.4576 |

## Binding-corner replay and signoff

At `ss_125C_1v62`, Icarus ran 17 bitstream cases on the routed gate netlist with SDF from an STA run that annotated 369 of 369 SPEF nets. All 17 timed cases failed with the stamped bench's original sampling intervals. All 17 zero-delay controls passed. For example, `top_io` passed all 5,409 checks at zero delay and failed 173 with SDF. Each timed report still discloses partial SDF annotation: klt dropped 3,912 conditional IOPATH entries, 40 edge-sensitive `ifnone` IOPATH entries, four TIMINGCHECK sections and 370 zero-delay interconnects. That is a limit of the simulator path, separate from net annotation. ADR-0007, written from the earlier partial-annotation figures, proposes registering slice inputs and requiring registered slice outputs, then adding a mid-LUT4 pipeline stage if needed. Closure on that proposed tile still requires a routed run at 20 ns across all 15 corners. [Replay summary][sdf] · [Timed top_io report](item7-fullspef/reports/bitstream_top_io.json) · [SDF source STA](item7-fullspef/sta.report.json) · [ADR-0007][adr]

T1 item 8 grades **met** for completeness of this report. Its hand-authored envelope binds the report bytes (`citation.input_verified: true`, `citation.attestation.tool_produced: false`). T1 item 5 (corner verification) and T1 item 7 (post-layout simulation) each grade **unmet / check_failed**. [Item 8 envelope](item8.json) · [Signoff record](../manifests/gf180-fpga.signoff.json)

[tile]: ../rtl/common/rtl/logic_tile_routed.v
[format]: https://github.com/2AMLogic/sky130-fpga/blob/42a8db00e138aa892a388b077a8ae2ea2ccab511/design/bitstream-format.md
[request]: ../layout/par.json
[def]: ../layout/logic_tile_routed.def
[par]: ../layout/records/step0-par.json
[seams]: ../layout/records/abutment.json
[drc]: ../layout/drc/tile.drc.json
[lvs]: ../layout/records/lvs.json
[erc]: ../layout/records/erc.json
[clock]: https://github.com/2AMLogic/gf180-fpga/issues/27#issuecomment-6661696040
[lef]: item5-24um/sta-lef-only.report.json
[spef]: item5-24um-fullspef/sta-spef.report.json
[extract]: item5-24um-fullspef/extract.report.json
[adr]: ../spec/decisions/0007-tile-change-for-20ns-timing-closure.md
[fdrc]: ../layout/drc/fabric.drc.json
[fabrec]: ../layout/records/fabric-2x2.json
[fbench]: ../verification/fabric/records/bitstream-2x2.result.json
[sdf]: item7-fullspef/run.json
