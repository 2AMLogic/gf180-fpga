# rtl

`common/` holds stamped copies of the PDK-independent tile RTL, FABulous
tile/fabric description and switch-matrix generator from `sky130-fpga`, listed
with commit and sha256 in `../reuse.lock.json`. Do not edit them; a divergence
needs a decision record (see `../spec/porting-plan.md`).

`fabric_2x2.v` is authored here: the RTL model of the 2×2 demonstration fabric
(spec row 7, `../layout/fabric_2x2.gds`), four instances of the stamped
`logic_tile_routed` wired at their seams as the FABulous description wires
LOGIC4. It is lint-gated (`../verification/lint_rtl.sh`) and exercised by
`../verification/fabric/tb_fabric_2x2_bitstream.v`; no timing content.
