# Roadmap

gf180-fpga ports the `sky130-fpga` LUT4-class eFPGA tile to the gf180mcu open PDK.

See the [signoff record](manifests/gf180-fpga.signoff.json) for item grades, the
[README](README.md#target-specification-ratified--see-spectarget-specmd) for the
current position on the maturity ladder, and the [work plan](WORK_PLAN.md) for
the backlog. The [pinned evidence tiers](https://github.com/2AMLogic/klayout-tools/blob/v0.9.2/docs/design-evidence-tiers.md)
define the T1 criteria.

## Sequencing

- **Tile timing and characterization.** Evaluate the tile change proposed in
  [ADR-0007](spec/decisions/0007-tile-change-for-20ns-timing-closure.md) against
  the 20 ns target across all 15 library corners. For a revised tile, run the
  SDF-annotated gate-level benches at the binding corner before updating the
  characterization report.
- **Full SPEF annotation.** Trace the slice-internal net names from extraction
  through the timing reader to find where annotation is lost before relying on
  extracted delays for those nets.
- **Utilization and metal stack.** Use the step-0 route with compliant tapcell
  spacing as the baseline for a utilization sweep. Claim the four-metal
  `gf180mcuB` stretch only after the tile closes on that stack.
- **Fabric and silicon.** Verify DRC, LVS and timing on a revised tile before
  using it in the 2×2 fabric. Recheck the assembled fabric, including DRC and
  bitstream-level tests, before pursuing a shuttle seat and silicon measurements.
