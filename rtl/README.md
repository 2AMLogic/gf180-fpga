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

`stepa/` is the two-stage tile that ADR-0007 Step A proposes for evaluation
(issue #346), authored here and outside the stamp. `lut4_slice_reg.v` is the
stamped slice with its `reg_sel` combinational bypass removed, so the output
register is mandatory; `logic_tile_routed_2stage.v` instantiates the stamped
`logic_tile_switch_matrix` and puts one register stage between it and the four
BELs, on `lut_in[15:0]` with `bel_en[3:0]` and `bel_sr[3:0]` registered in the
same stage. Ports and the 158-bit `cfg` layout are the stamped tile's, so the
same bitstream configures it; `cfg[17*i+16]` (`reg_sel`) has no effect. A BEL
output reflects the tile inputs of two clocks earlier. It is not adopted:
`layout/`, the fabric model and the signoff record use the stamped tile. The
measurements are in `../measurements/item5-stepa/`, the bitstream bench in
`../verification/stepa/`.

`stepb/` is the three-stage tile of ADR-0007 Step B (`logic_tile_routed_3stage.v`,
`lut4_middle.v`, `lut4_output.v`) and `fabric_2x2_3stage.v`, the 2×2 model built
from four of them on the seam map of `fabric_2x2.v` (issue #386). Neither is
adopted. A BEL takes three clocks; `stepb/MAPPING.md` states what that means for
mapping, and `../verification/fabric_stepb/` holds the fabric bench.
