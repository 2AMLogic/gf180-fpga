// lut4_slice_midreg.v
//
// LUT4 split across a MID-LEVEL REGISTER, then the mandatory output
// flip-flop: the BEL of the three-stage tile that ADR-0007 Step B proposes
// for evaluation (issue #373). Developed from rtl/stepa/lut4_slice_reg.v
// (the Step A BEL), which is itself the stamped rtl/common/rtl/lut4_slice.v
// (sky130-fpga) without its combinational bypass; nothing under rtl/common/
// is edited.
//
// The stamped 16:1 mux `lut_init[in]` is a tree of 4:1 muxes. Step B puts a
// register between its two levels (ADR-0007 Decision section 2.2):
//
//   level 1   four 4:1 muxes on in[1:0], one per value of in[3:2]:
//             lvl1[k] = lut_init[4*k + in[1:0]]
//   ---- mid-level register: lvl1_q[3:0] ----
//   level 2   one 4:1 mux on in[3:2]: lut_out = lvl1_q[in[3:2]]
//             = lut_init[in] of the clock before, as the stamped slice
//             computes it combinationally
//
// Everything the output flip-flop needs to act on that value must arrive
// with it, so three more things cross the mid-level register on the same
// edge:
//
//   - sel_hi_q  in[3:2], the level-2 select: the level-1 results of clock n
//               belong to the inputs of clock n, and so does their select;
//   - ce_q, rst_q
//               the slice's clock enable and synchronous reset. The output
//               flip-flop of clock n+1 must see the enable and reset that
//               were on the slice when its data was captured (clock n),
//               not those of clock n+1: with EN low the LUT output must be
//               held, not replaced by the next vector's.
//
// Behaviour per clock is the stamped slice's, delayed by one more clock:
//   ff_q <= rst_q ? 0 : ce_q ? lut_out : ff_q
// with reset over the enable and reset value 0. `in`, `rst` and `ce` are
// expected to be the Step A tile's registered inputs (logic_tile_routed_
// 3stage.v), so the BEL adds two registers to the tile's pipeline.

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
        /* verilator lint_off WIDTHEXPAND */
        for (k = 0; k < 4; k = k + 1)
            lvl1_q[k] <= lut_init[4*k + in[1:0]];
        /* verilator lint_on WIDTHEXPAND */
        sel_hi_q <= in[3:2];
        ce_q     <= ce;
        rst_q    <= rst;
    end

    // level 2 of the LUT4 mux tree, on the registered level-1 results
    wire lut_out = lvl1_q[sel_hi_q];

    // output flip-flop: the stamped enable / reset behaviour
    reg ff_q;
    always @(posedge clk) begin
        if (rst_q)
            ff_q <= 1'b0;
        else if (ce_q)
            ff_q <= lut_out;
    end

    assign out = ff_q;

endmodule

`default_nettype wire
