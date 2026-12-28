// lut4_slice_midreg_en_early.v
//
// Negative control for tb_logic_tile_3stage_bitstream: the Step B BEL of
// rtl/stepb/lut4_slice_midreg.v with its clock enable and synchronous reset
// left one cycle early -- the output flip-flop sees the enable and reset of
// the tile's input register directly, while the LUT data goes through the
// mid-level register as designed. A correct tile aligns EN and SR with the
// data (ADR-0007 Step B); the bench's back-to-back enable / reset check must
// FAIL on this copy (issue #373). Everything else is the rtl/stepb/ file,
// unchanged.

`default_nettype none
`timescale 1ns/1ps

module lut4_slice_midreg (
    input  wire        clk,       // shared tile clock
    input  wire        rst,       // synchronous, active-high reset
    input  wire        ce,        // per-slice clock enable for the output FF
    input  wire [3:0]  in,        // 4 LUT inputs
    input  wire [15:0] lut_init,  // bitstream-configured LUT4 truth table
    output wire        out        // registered LUT4 output
);

    // level 1 of the LUT4 mux tree and the mid-level register
    reg [3:0] lvl1_q;
    reg [1:0] sel_hi_q;
    reg       ce_q;
    reg       rst_q;
    integer   k;
    always @(posedge clk) begin
        for (k = 0; k < 4; k = k + 1)
            lvl1_q[k] <= lut_init[4*k + in[1:0]];
        sel_hi_q <= in[3:2];
        ce_q     <= ce;
        rst_q    <= rst;
    end

    // level 2 of the LUT4 mux tree, on the registered level-1 results
    wire lut_out = lvl1_q[sel_hi_q];

    // output flip-flop: the stamped enable / reset behaviour
    reg ff_q;
    always @(posedge clk) begin
        if (rst)                              // NEGATIVE CONTROL: the enable and
            ff_q <= 1'b0;                     // reset reach the output register one
        else if (ce)                          // cycle early, unregistered
            ff_q <= lut_out;
    end

    assign out = ff_q;

endmodule

`default_nettype wire
