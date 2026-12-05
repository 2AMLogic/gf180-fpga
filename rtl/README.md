# rtl

`common/` holds stamped copies of the PDK-independent tile RTL, FABulous
tile/fabric description and switch-matrix generator from `sky130-fpga`, listed
with commit and sha256 in `../reuse.lock.json`. Do not edit them; a divergence
needs a decision record (see `../spec/porting-plan.md`).

`fabric_2x2.v` is authored here: the RTL model of the 2×2 demonstration fabric
(spec row 7, `../layout/fabric_2x2.gds`), four instances of the stamped
`logic_tile_routed` with same-index tracks joined on facing edges. For example,
the left tile's `e_out` drives its neighbour's `w_in`, which the wrapper names
`E1BEG → W1END`. The stamped `LOGIC4.csv` routes `E1BEG → E1END` and uses the
same direction at both endpoints for west, north and south as well. Mapping
FABulous routes onto this layout requires translating the receiving endpoints.
RTL lint and the assembly bench exercise this physical model
(`../verification/lint_rtl.sh`, `../verification/fabric/tb_fabric_2x2_bitstream.v`).
