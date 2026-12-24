// lut4_slice_reg.v
//
// LUT4 + MANDATORY output flip-flop: the BEL of the two-stage tile that
// ADR-0007 Step A proposes for evaluation (issue #346).
//
// Derived from the stamped rtl/common/rtl/lut4_slice.v (sky130-fpga), which
// this repository does not edit. The one functional change is the removal of
// the single-cycle combinational bypass `assign out = reg_sel ? ff_q : lut_out`
// that made the output register optional. Everything else is the stamped
// behaviour:
//
//   - the 16-bit truth table indexed by the 4-bit input vector;
//   - one output flip-flop with a synchronous, active-high reset that takes
//     priority over the per-slice clock enable, reset value 0.
//
// `reg_sel` (cfg[17*i + 16]) is no longer an input of this module: with the
// register mandatory it has no effect on the output. The tile keeps the
// 158-bit cfg layout, so that bit stays where the bitstream puts it.
//
// The inputs of this slice are expected to be registered (see
// logic_tile_routed_2stage.v): the LUT4 mux tree is then one pipeline stage
// between the input register and ff_q.

`default_nettype none
`timescale 1ns/1ps

module lut4_slice_reg (
    input  wire        clk,       // shared tile clock
    input  wire        rst,       // synchronous, active-high reset
    input  wire        ce,        // per-slice clock enable for the output FF
    input  wire [3:0]  in,        // 4 LUT inputs
    input  wire [15:0] lut_init,  // bitstream-configured LUT4 truth table
    output wire        out        // registered LUT4 output
);

    wire lut_out = lut_init[in];

    reg ff_q;
    always @(posedge clk) begin
        if (rst)
            ff_q <= 1'b0;
        else if (ce)
            ff_q <= lut_out;
    end

    assign out = ff_q;

endmodule

`default_nettype wire
