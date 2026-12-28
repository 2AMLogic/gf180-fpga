# Roadmap

gf180-fpga ports the `sky130-fpga` LUT4-class eFPGA tile to the gf180mcu open PDK.

See the [signoff record](manifests/gf180-fpga.signoff.json) for item grades, the
[README](README.md#target-specification-ratified--see-spectarget-specmd) for the
current position on the maturity ladder, and the [work plan](WORK_PLAN.md) for
the backlog. The [pinned evidence tiers](https://github.com/2AMLogic/klayout-tools/blob/v0.10.14/docs/design-evidence-tiers.md)
define the T1 criteria.

## Sequencing

- **Tile timing and characterization.** Evaluate the tile change proposed in
  [ADR-0007](spec/decisions/0007-tile-change-for-20ns-timing-closure.md) against
  the 20 ns target across all 15 library corners. For a revised tile, run the
  SDF-annotated gate-level benches at the binding corner before updating the
  characterization report.
- **Full SPEF annotation.** Traced (#347): the extract ran without klt's
  `--def-pins`, so 36 slice nets were renamed in the SPEF and 333 of 369 nets
  annotated. With the flag all 369 annotate and the typical corner
  `tt_025C_1v80` fails at `-0.56 ns` (`measurements/item5-24um-fullspef/`).
  Extracts now pass the flag and `measurements/check_spef_annotation.py`
  gates every record. Still sequenced: re-emit the item 7 SDF from a fully
  annotated STA before relying on its timed benches, and time any revised
  tile with the flag.
- **Utilization and metal stack.** Use the step-0 route with compliant tapcell
  spacing as the baseline for a utilization sweep. Claim the four-metal
  `gf180mcuB` stretch only after the tile closes on that stack.
- **Fabric and silicon.** Verify DRC, LVS and timing on a revised tile before
  using it in the 2×2 fabric. Recheck the assembled fabric, including DRC and
  bitstream-level tests, before pursuing a shuttle seat and silicon measurements.
