// fabric_2x2_broken.v
//
// NEGATIVE CONTROL for verification/fabric/tb_fabric_2x2_bitstream.v (kept
// outside rtl/ and verification/common/, like item9's broken copies): a copy
// of rtl/fabric_2x2.v in which the E/W seam at y=0 has the west-input tracks
// 0 and 1 of tile (1,0) crossed, so (1,0).w_in[1] is driven by (0,0).e_out[0]
// and (1,0).w_in[0] by (0,0).e_out[1]. Every other wire is the good one. The
// bench must FAIL against this DUT; never fix it.

`default_nettype none
`timescale 1ns/1ps

module fabric_2x2 (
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
    wire [3:0] tin  [0:3][0:1][0:1];
    wire [3:0] tout [0:3][0:1][0:1];

    genvar x, y;
    generate
        for (x = 0; x < 2; x = x + 1) begin : g_x
            for (y = 0; y < 2; y = y + 1) begin : g_y
                logic_tile_routed u_tile (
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
    // BROKEN: tracks 0 and 1 crossed at the y=0 seam
    assign tin[3][1][0] = {tout[1][0][0][3:2], tout[1][0][0][0], tout[1][0][0][1]};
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
