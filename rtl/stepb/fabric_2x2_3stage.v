// fabric_2x2_3stage.v
//
// The 2x2 demonstration fabric built from four three-stage tiles
// (logic_tile_routed_3stage, ADR-0007 Step B; issue #386). Evaluation model
// only: the fabric of record (rtl/fabric_2x2.v), its layout and its records
// use the stamped tile. Seam map, boundary bit order and ports are those of
// rtl/fabric_2x2.v: bits [3:0] of a boundary bus belong to the tile at index 0
// along that edge, bits [7:4] to the tile at index 1, and
//   tile(x,y).n_out[t] -> tile(x,y+1).s_in[t]   tile(x,y).n_in[t] <- tile(x,y+1).s_out[t]
//   tile(x,y).e_out[t] -> tile(x+1,y).w_in[t]   tile(x,y).e_in[t] <- tile(x+1,y).w_out[t]
// A BEL takes three clocks; tracks and seams add none. What a mapping tool has
// to know is in rtl/stepb/MAPPING.md. No timing content.

`default_nettype none
`timescale 1ns/1ps

module fabric_2x2_3stage (
    input  wire         clk,
    input  wire [157:0] cfg_x0_y0,
    input  wire [157:0] cfg_x1_y0,
    input  wire [157:0] cfg_x0_y1,
    input  wire [157:0] cfg_x1_y1,
    input  wire [7:0]   s_in,
    output wire [7:0]   s_out,
    input  wire [7:0]   n_in,
    output wire [7:0]   n_out,
    input  wire [7:0]   w_in,
    output wire [7:0]   w_out,
    input  wire [7:0]   e_in,
    output wire [7:0]   e_out
);

    // [dir][x][y], dir: 0=N 1=E 2=S 3=W
    /* verilator lint_off UNOPTFLAT */
    // A tile's switch matrix is a configured combinational path from its
    // input tracks to its output tracks, so the seam wiring is a structural
    // combinational ring around the fabric. Whether it is closed is a property
    // of the configuration, not of this wiring: a configuration must not
    // close it (the stamped single-tile harness breaks such cycles with its
    // 100 ps loopback delay for the same reason), and the assembly bench
    // drives every output track off its routes to constant 0.
    wire [3:0] tin  [0:3][0:1][0:1];
    wire [3:0] tout [0:3][0:1][0:1];
    /* verilator lint_on UNOPTFLAT */

    genvar x, y;
    generate
        for (x = 0; x < 2; x = x + 1) begin : g_x
            for (y = 0; y < 2; y = y + 1) begin : g_y
                logic_tile_routed_3stage u_tile (
                    .clk(clk),
                    .cfg((x == 0 && y == 0) ? cfg_x0_y0 : (x == 1 && y == 0) ? cfg_x1_y0 :
                         (x == 0) ? cfg_x0_y1 : cfg_x1_y1),
                    .n_in(tin[0][x][y]), .e_in(tin[1][x][y]),
                    .s_in(tin[2][x][y]), .w_in(tin[3][x][y]),
                    .n_out(tout[0][x][y]), .e_out(tout[1][x][y]),
                    .s_out(tout[2][x][y]), .w_out(tout[3][x][y])
                );
            end
        end
    endgenerate

    // E/W seams: tile (0,y) east edge abuts tile (1,y) west edge
    assign tin[3][1][0] = tout[1][0][0];
    assign tin[1][0][0] = tout[3][1][0];
    assign tin[3][1][1] = tout[1][0][1];
    assign tin[1][0][1] = tout[3][1][1];
    // N/S seams: tile (x,0) north edge abuts tile (x,1) south edge
    assign tin[2][0][1] = tout[0][0][0];
    assign tin[0][0][0] = tout[2][0][1];
    assign tin[2][1][1] = tout[0][1][0];
    assign tin[0][1][0] = tout[2][1][1];

    // boundary: south and north
    assign tin[2][0][0] = s_in[3:0];
    assign tin[2][1][0] = s_in[7:4];
    assign s_out[3:0]   = tout[2][0][0];
    assign s_out[7:4]   = tout[2][1][0];
    assign tin[0][0][1] = n_in[3:0];
    assign tin[0][1][1] = n_in[7:4];
    assign n_out[3:0]   = tout[0][0][1];
    assign n_out[7:4]   = tout[0][1][1];
    // boundary: west and east
    assign tin[3][0][0] = w_in[3:0];
    assign tin[3][0][1] = w_in[7:4];
    assign w_out[3:0]   = tout[3][0][0];
    assign w_out[7:4]   = tout[3][0][1];
    assign tin[1][1][0] = e_in[3:0];
    assign tin[1][1][1] = e_in[7:4];
    assign e_out[3:0]   = tout[1][1][0];
    assign e_out[7:4]   = tout[1][1][1];

endmodule

`default_nettype wire
