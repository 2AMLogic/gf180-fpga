# gf180-fpga

A small open-bitstream eFPGA tile on the
[gf180mcu](https://github.com/google/gf180mcu-pdk) open PDK — one LUT4-class
logic tile and a small demonstration fabric — designed by AI agents driving
[klayout-tools](https://github.com/2AMLogic/klayout-tools), the
[FABulous](https://github.com/FPGA-Research-Manchester/FABulous) fabric
description format, and the open-source Icarus, Yosys, nextpnr and
OpenROAD flow.

**The spec is ratified. The routed tile passes curated-deck DRC, LVS and supply ERC.**
The tile RTL, FABulous description and bitstream-level tests are vendored from
`sky130-fpga`. The [tapcell fix](../../issues/55) reduced tile violations on
the curated gf180mcu deck from 46 to zero, meeting [T1 item 3](../../issues/23).
The [assembled 2×2 fabric](../../issues/53) also has zero violations
on that deck and passes an RTL-level bitstream assembly bench. The
[PDK-native deck](layout/README.md#pdk-native-drc-issue-353-7-findings-on-each-stream)
is not clean on either: seven metal and active density rules (the stream
database unit it also flagged was fixed in #358). [Fabric LVS](layout/README.md#fabric-lvs-spec-row-8-issue-352)
is `mismatch` against the RTL as written, because the layout routes no common
clock, and `match` with the clock split per tile. Fabric supply ERC is `clean`
with four separate islands per supply.
At the pre-registered 20 ns clock, the [tile timing results](measurements/characterization.md)
show that hold passes at all 15 corners. With fully annotated extracted
parasitics, setup passes at 12 of 15: it fails at the two slow-slow (ss)
1.62 V corners (worst `-31.7431 ns`) and at `tt_025C_1v80` (`-0.56155 ns`).
LEF-only timing fails at the two ss corners alone. The committed
[T1 signoff record](manifests/gf180-fpga.signoff.json) grades corner
verification (item 5), post-layout verification (item 7), and structural
power delivery (item 11) as unmet. The tile supply ERC report is clean.
Partial LEF rule coverage in the place-and-route record keeps
[item 11 unmet](layout/README.md#supply-erc-and-power-delivery-t1-item-11-issue-30).
The committed LVS record reports a match.

At 20 ns with extracted parasitics, the experimental
[ADR-0007 Step B tile](measurements/item5-stepb/README.md) passes hold
at all 15 corners on both libraries. Setup passes at 13 of 15 corners on each
library, with misses at the two slow-slow 1.62 V corners.

Measured tile area and an estimated shuttle cost per LUT4:
[`measurements/cost-per-lut.md`](measurements/cost-per-lut.md).

**Built agent-native.** Every specification, decision record, testbench, and
line of documentation here is produced by AI agents working from a ratified
spec and an append-only evidence trail — not human-authored work that agents
merely assisted with. Verification is the product: every claim traces to a
recorded result. Where the agents hit friction with the open-source tooling —
most often [klayout-tools](https://github.com/2AMLogic/klayout-tools) — that
friction is filed as a public issue against the tool itself, so the fix
benefits everyone using gf180mcu, not just this repo.

## Why this block, on this PDK

This is a **port, not a new design.** [sky130-fpga](https://github.com/2AMLogic/sky130-fpga)
carries the same tile on sky130: a ratified tile spec (4× LUT4, one output
flip-flop per LUT, no carry chain in v1, a FABulous-style switch matrix with
4 general-purpose tracks per edge, a 2×2 to 4×4 single-tile-type
demonstration fabric, an open bitstream), its framework choice, and a
physical-design and timing-characterization path. The architecture is the
constant; **the PDK is the variable.**

What changes on gf180mcu is everything physical:

- **A different standard-cell library and metal stack.** The tile is placed
  and routed with the gf180mcu standard cells, at a coarser routing pitch
  than sky130, on whichever of the PDK's metal-stack options the spec
  chooses. A switch matrix is the
  most routing-dense structure on a die, so the tile's area, its routing
  congestion and whether it closes at all are the central question.
- **Timing is re-earned.** No sky130 timing number transfers. Every timing
  claim here comes from characterized gf180mcu data at its own corners.
- **Larger devices, longer wires.** At 180 nm the balance between cell
  delay and wire delay in the switch matrix differs from 130 nm, which is
  exactly what a port is meant to expose.

## Target specification (ratified — see [`spec/target-spec.md`](spec/target-spec.md))

Port parity: the architectural rows are `sky130-fpga`'s tile spec, unchanged.
The physical and timing rows are re-derived here and ratified by
[ADR-0001](spec/decisions/0001-ratify-target-spec.md); the porting plan is
[`spec/porting-plan.md`](spec/porting-plan.md).

| Parameter | Fallback | Target | Stretch |
|---|---|---|---|
| Logic tile | 4× LUT4 + 1 FF per LUT, no carry (inherited) | same | carry chain as a later tile revision |
| Routing | 4 tracks/edge, FABulous-style switch matrix (inherited) | same | — |
| Demonstration fabric | 2×2 tiles | 2×2 to 4×4, single tile type | — |
| Bitstream | open, documented, FABulous-generated (inherited) | same | — |
| Library, supply | `gf180mcu_fd_sc_mcu9t5v0`, 3.3 V flavour | `gf180mcu_fd_sc_mcu7t5v0`, 5.0 V flavour | — |
| Metal stack | `gf180mcuD`, Metal5 also allowed for matrix signals | `gf180mcuD` (5 metals), matrix on Metal2–Metal4 | 4-metal `gf180mcuB` |
| Tile area / aspect | same tile at lower utilization | abuts in a grid, aspect 1:2 to 2:1, area reported as measured (no ceiling ratified) | — |
| Tile physical design | DRC/LVS clean on the tile | DRC/LVS clean on tile and assembled fabric, routed without congestion overrides | SDF-annotated gate-level re-simulation |
| Timing | setup/hold-clean at all 15 library corners at a relaxed 20 ns clock | same at a period pre-registered before the run | Fmax from bisected, characterized data |

Maturity ladder: framework and port plan → tile spec ratified → tile RTL
and fabric description passing bitstream-level tests → tile layout
DRC/LVS-clean → tile timing characterized → demonstration fabric assembled
and re-verified → shuttle seat → measured silicon.
**Current position.** The routed tile and assembled 2×2 fabric pass curated-deck
DRC. The tile also passes LVS and supply ERC. The PDK-native deck reports
density violations on both. Fabric LVS is `mismatch` against
the RTL (`match` with the clock split per tile); fabric supply ERC is `clean`
with four islands per supply.
At 20 ns with extracted parasitics, the tile misses setup at the two ss 1.62 V
corners and at `tt_025C_1v80`, and passes hold at all 15 corners. [T1 signoff record](manifests/gf180-fpga.signoff.json).

## Tool flow

- **Fabric description**: FABulous tile/fabric format, as in `sky130-fpga`.
- **Verification**: Icarus Verilog, bitstream-level tests on the simulated
  fabric.
- **Synthesis and mapping**: Yosys; nextpnr for mapping user designs onto
  the fabric.
- **Physical design**: OpenROAD place-and-route; layout, DRC, LVS and STA
  through klayout-tools (`klt`).
- **One-command demo**: `./flow/blinky.sh` takes a blinky from RTL to a
  bitstream to a simulated blink, open tools only, from a clean clone — the
  newcomer's path, with the measured wall clock and tool versions in
  [`flow/README.md`](flow/README.md) (experimental single-tile harness; a
  functional bitstream-level result, no timing claim).

## Repo layout

```
spec/          ratified spec + decision records + porting plan
rtl/           tile RTL + fabric description (shared material under rtl/common/)
verification/  bitstream-level testbenches + results (shared material under verification/common/)
reuse.lock.json  vendored files: source commit + sha256 (spec/check_reuse_lock.py)
layout/        tile GDS, routed DEF, DRC/LVS reports (klayout-tools driven)
measurements/  characterization data (item5/); silicon measurements empty until tape-out
```

## License

Apache License 2.0 — see [LICENSE](LICENSE).
