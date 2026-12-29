`default_nettype none
`timescale 1ns/1ps

module lut4_output (
    input wire clk, ce, rst,
    input wire [3:0] partial,
    input wire [1:0] sel,
    output reg out
);
    always @(posedge clk) begin
        if (rst) out <= 1'b0;
        else if (ce) out <= partial[sel];
    end
endmodule

`default_nettype wire
