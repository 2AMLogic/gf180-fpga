// The low two address bits select one entry in each quarter of the LUT.
// Capture those four results with the upper address bits and BEL controls.
`default_nettype none
`timescale 1ns/1ps

module lut4_middle (
    input wire clk, ce, rst,
    input wire [3:0] in,
    input wire [15:0] lut_init,
    output reg [3:0] partial_q,
    output reg [1:0] select_q,
    output reg ce_q, rst_q
);
    genvar i;
    generate
        for (i = 0; i < 4; i = i + 1) begin : quarter
            wire [3:0] entries = lut_init[4*i +: 4];
            always @(posedge clk) partial_q[i] <= entries[in[1:0]];
        end
    endgenerate
    always @(posedge clk) begin
        select_q <= in[3:2];
        ce_q <= ce;
        rst_q <= rst;
    end
endmodule

`default_nettype wire
