// Latency control: run the same bitstream on logic_tile_routed_2stage.
`timescale 1ns/1ps
module logic_tile_routed_3stage (
    input wire clk,
    input wire [157:0] cfg,
    input wire [3:0] n_in, e_in, s_in, w_in,
    output wire [3:0] n_out, e_out, s_out, w_out
);
    logic_tile_routed_2stage dut (.*);
endmodule
