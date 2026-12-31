// unpipelined_as_2stage.v
//
// Negative control for tb_logic_tile_2stage_bitstream: the stamped,
// UNPIPELINED composition of rtl/common/rtl/logic_tile_routed.v (input switch
// matrix, four lut4_slice with the reg_sel combinational bypass) under the
// module name of the two-stage tile. The adapted bench must FAIL on it
// (issue #346): its oracles expect a registered tile whose outputs change
// two clocks per BEL after the pads, not within the cycle.
//
// A port-only adapter: the tile under test is the stamped module itself,
// compiled with its stamped submodules from the bench table.

`timescale 1ns/1ps
module logic_tile_routed_2stage (
    input wire clk,
    input wire [157:0] cfg,
    input wire [3:0] n_in, e_in, s_in, w_in,
    output wire [3:0] n_out, e_out, s_out, w_out
);
    logic_tile_routed dut (.*);
endmodule
