// tb_fabric_2x2_bitstream.v
//
// Self-checking bitstream-level bench for the 2x2 demonstration fabric
// (spec row 7, issue #254) on the RTL model rtl/fabric_2x2.v: four
// logic_tile_routed tiles, each loaded with a 158-bit configuration composed
// from the stamped single-tile bit layout (verification/common/bitstream/
// logic4_configmem.map; matrix select codes per rtl/common/rtl/
// logic_tile_switch_matrix.v and tb_logic_tile_routed.v), driving known
// patterns from fabric boundary inputs across internal seams to boundary
// outputs. RTL level only: no timing.
//
// Routes (all four tracks carry distinct random patterns, so a crossed
// track index, an open seam or a mis-set select is caught; every boundary
// output off the route must stay 0):
//   ew   both E/W seams (y=0, y=1), each both ways: forward e_out -> w_in
//        through a LUT in each tile, reverse w_out -> e_in by track forwarding
//   ns   both N/S seams (x=0, x=1), each both ways, n_out -> s_in and
//        s_out -> n_in
//   l1..l4  two-seam corner routes through three tiles (turn in the middle tile)
//   u    three-seam route through all four tiles
//   reg_src  a registered BEL output crosses a seam into a neighbour LUT
//   reg_en   the neighbour's track carries the clock enable across the seam
//
// Prints a CFG:/PATH: pair per route (configuration, route, expectation) and
// a final PASS:/FAIL: verdict.

`timescale 1ns/1ps

module tb_fabric_2x2_bitstream;

    localparam T00 = 0, T10 = 1, T01 = 2, T11 = 3;   // tile x + 2*y
    localparam N = 0, E = 1, S = 2, W = 3;
    localparam VEC = 32;

    reg          clk = 1'b0;
    reg  [157:0] tcfg [0:3];
    wire [157:0] cfg00 = tcfg[T00];
    wire [157:0] cfg10 = tcfg[T10];
    wire [157:0] cfg01 = tcfg[T01];
    wire [157:0] cfg11 = tcfg[T11];
    reg  [7:0]   s_in, n_in, w_in, e_in;
    wire [7:0]   s_out, n_out, w_out, e_out;
    wire [31:0]  outs = {e_out, w_out, n_out, s_out};
    integer      seed = 32'h02540001;
    integer      checks = 0, fails = 0, paths = 0;

    fabric_2x2 dut (
        .clk(clk),
        .cfg_x0_y0(cfg00), .cfg_x1_y0(cfg10), .cfg_x0_y1(cfg01), .cfg_x1_y1(cfg11),
        .s_in(s_in), .s_out(s_out), .n_in(n_in), .n_out(n_out),
        .w_in(w_in), .w_out(w_out), .e_in(e_in), .e_out(e_out)
    );

    always #5 clk = ~clk;

    task chk(input [8*48-1:0] what, input [31:0] got, input [31:0] exp);
        begin
            checks = checks + 1;
            if (got !== exp) begin
                fails = fails + 1;
                if (fails <= 20) $display("FAIL: %0s got=%h exp=%h (t=%0t)", what, got, exp, $time);
            end
        end
    endtask

    // --- per-tile configuration builders (bit positions as tb_logic_tile_routed.v)
    task set_lut(input integer tl, input integer n, input [15:0] init, input rs);
        begin tcfg[tl][17*n +: 16] = init; tcfg[tl][17*n + 16] = rs; end
    endtask
    task set_lutin(input integer tl, input integer n, input integer k, input integer d);
        begin tcfg[tl][68 + 48 + 2*(4*n + k) +: 2] = d[1:0]; end
    endtask
    task set_trk(input integer tl, input integer d, input integer t, input integer code);
        begin tcfg[tl][68 + 3*(4*d + t) +: 3] = code[2:0]; end
    endtask
    task set_en(input integer tl, input integer n, input integer d);
        begin tcfg[tl][68 + 82 + 2*n +: 2] = d[1:0]; end
    endtask
    task set_sr(input integer tl, input integer d);
        begin tcfg[tl][68 + 80 +: 2] = d[1:0]; end
    endtask

    // output-track driver code: output edge `dout` takes the same-index input
    // track of edge `din` (the other edges in ascending order, `dout` skipped)
    function integer fwd(input integer dout, input integer din);
        fwd = (din > dout) ? din - 1 : din;
    endfunction

    function [15:0] buf_pin(input integer k);
        buf_pin = (k == 0) ? 16'hAAAA : (k == 1) ? 16'hCCCC : (k == 2) ? 16'hF0F0 : 16'hFF00;
    endfunction

    // BEL `bel` of tile `tl` buffers its input pin `t`, read from edge `din`,
    // onto output track t of edge `dout`
    task buf_tile(input integer tl, input integer bel, input integer t, input integer din, input integer dout);
        begin
            set_lut(tl, bel, buf_pin(t), 1'b0);
            set_lutin(tl, bel, t, din);
            set_trk(tl, dout, t, 3 + bel);
        end
    endtask

    // every output track to constant 0, every BEL to constant 0: nothing crosses
    // a seam unless a route below sets it
    task clear_all;
        integer tl, d, t, n, k;
        begin
            for (tl = 0; tl < 4; tl = tl + 1) begin
                tcfg[tl] = 158'd0;
                for (d = 0; d < 4; d = d + 1)
                    for (t = 0; t < 4; t = t + 1) set_trk(tl, d, t, 7);
                for (n = 0; n < 4; n = n + 1) begin
                    set_lut(tl, n, 16'h0000, 1'b0);
                    for (k = 0; k < 4; k = k + 1) set_lutin(tl, n, k, N);
                    set_en(tl, n, N);
                end
                set_sr(tl, N);
            end
        end
    endtask

    task report(input [8*12-1:0] id, input [8*400-1:0] route, input [8*200-1:0] expected, input integer nvec, input integer nchk);
        begin
            paths = paths + 1;
            $display("CFG: id=%0s t00=%040x t10=%040x t01=%040x t11=%040x", id, tcfg[T00], tcfg[T10], tcfg[T01], tcfg[T11]);
            $display("PATH: id=%0s route=\"%0s\" expect=\"%0s\" vectors=%0d checks=%0d", id, route, expected, nvec, nchk);
        end
    endtask

    // one $random draw per value, taken from bits 16..23: the low bits of the
    // reference generator have short periods
    task automatic rand8(output [7:0] v);
        begin v = $random(seed) >> 16; end
    endtask

    task next_vec;
        begin
            rand8(s_in);
            rand8(n_in);
            rand8(w_in);
            rand8(e_in);
            #1;
        end
    endtask

    function [31:0] place(input [7:0] bus, input integer pos);
        place = {24'b0, bus} << pos;
    endfunction

    integer i, t, k;
    reg dat, en, rst, exp_q;
    reg [31:0] exp_w, rv;

    // two-seam and three-seam single routes: the input bus reaches exactly one
    // boundary output slice, everything else stays 0
    task run_route(input [8*12-1:0] id, input [8*400-1:0] route, input [8*200-1:0] expected,
                   input integer in_bus, input integer pos);
        integer v;
        begin
            for (v = 0; v < VEC; v = v + 1) begin
                next_vec;
                case (in_bus)
                    0: chk(id, outs, place(s_in[3:0], pos));
                    1: chk(id, outs, place(s_in[7:4], pos));
                    2: chk(id, outs, place(n_in[3:0], pos));
                    3: chk(id, outs, place(n_in[7:4], pos));
                endcase
            end
            report(id, route, expected, VEC, VEC);
        end
    endtask

    initial begin
        s_in = 8'b0; n_in = 8'b0; w_in = 8'b0; e_in = 8'b0;

        // ---- ew: both E/W seams, both directions ---------------------------
        clear_all;
        for (t = 0; t < 4; t = t + 1) begin
            buf_tile(T00, t, t, S, E);       // (0,0): s_in[t] -> e_out[t]
            buf_tile(T10, t, t, W, E);       // (1,0): w_in[t] -> e_out[t]
            set_trk(T10, W, t, fwd(W, S));   // (1,0): w_out[t] <- s_in[4+t]
            set_trk(T00, S, t, fwd(S, E));   // (0,0): s_out[t] <- e_in[t]
            buf_tile(T01, t, t, N, E);       // (0,1): n_in[t] -> e_out[t]
            buf_tile(T11, t, t, W, E);       // (1,1): w_in[t] -> e_out[t]
            set_trk(T11, W, t, fwd(W, N));   // (1,1): w_out[t] <- n_in[4+t]
            set_trk(T01, N, t, fwd(N, E));   // (0,1): n_out[t] <- e_in[t]
        end
        for (i = 0; i < VEC; i = i + 1) begin
            next_vec;
            exp_w = {n_in[3:0], s_in[3:0], 8'b0, 4'b0, n_in[7:4], 4'b0, s_in[7:4]};
            chk("ew", outs, exp_w);
        end
        report("ew",
               "seam y=0: s_in[3:0] > (0,0).LUT[t] > e_out[t] > SEAM > (1,0).w_in[t] > LUT[t] > e_out[3:0]; s_in[7:4] > (1,0).w_out[t] > SEAM > (0,0).e_in[t] > s_out[3:0]; seam y=1: n_in[3:0] > (0,1).LUT[t] > e_out[t] > SEAM > (1,1).w_in[t] > LUT[t] > e_out[7:4]; n_in[7:4] > (1,1).w_out[t] > SEAM > (0,1).e_in[t] > n_out[3:0]",
               "e_out[3:0]==s_in[3:0], s_out[3:0]==s_in[7:4], e_out[7:4]==n_in[3:0], n_out[3:0]==n_in[7:4], other outputs 0",
               VEC, VEC);

        // ---- ns: both N/S seams, both directions ---------------------------
        clear_all;
        for (t = 0; t < 4; t = t + 1) begin
            buf_tile(T00, t, t, W, N);       // (0,0): w_in[t] -> n_out[t]
            buf_tile(T01, t, t, S, W);       // (0,1): s_in[t] -> w_out[t]
            set_trk(T01, S, t, fwd(S, W));   // (0,1): s_out[t] <- w_in[4+t]
            set_trk(T00, S, t, fwd(S, N));   // (0,0): s_out[t] <- n_in[t]
            buf_tile(T10, t, t, E, N);       // (1,0): e_in[t] -> n_out[t]
            buf_tile(T11, t, t, S, E);       // (1,1): s_in[t] -> e_out[t]
            set_trk(T11, S, t, fwd(S, E));   // (1,1): s_out[t] <- e_in[4+t]
            set_trk(T10, S, t, fwd(S, N));   // (1,0): s_out[t] <- n_in[t]
        end
        for (i = 0; i < VEC; i = i + 1) begin
            next_vec;
            exp_w = {e_in[3:0], 4'b0, w_in[3:0], 4'b0, 8'b0, e_in[7:4], w_in[7:4]};
            chk("ns", outs, exp_w);
        end
        report("ns",
               "seam x=0: w_in[3:0] > (0,0).LUT[t] > n_out[t] > SEAM > (0,1).s_in[t] > LUT[t] > w_out[7:4]; w_in[7:4] > (0,1).s_out[t] > SEAM > (0,0).n_in[t] > s_out[3:0]; seam x=1: e_in[3:0] > (1,0).LUT[t] > n_out[t] > SEAM > (1,1).s_in[t] > LUT[t] > e_out[7:4]; e_in[7:4] > (1,1).s_out[t] > SEAM > (1,0).n_in[t] > s_out[7:4]",
               "w_out[7:4]==w_in[3:0], s_out[3:0]==w_in[7:4], e_out[7:4]==e_in[3:0], s_out[7:4]==e_in[7:4], other outputs 0",
               VEC, VEC);

        // ---- two-seam corner routes through three tiles --------------------
        clear_all;
        for (t = 0; t < 4; t = t + 1) begin
            buf_tile(T00, t, t, S, E);       // (0,0): s_in[t] -> e_out[t]
            set_trk(T10, N, t, fwd(N, W));   // (1,0): n_out[t] <- w_in[t]
            buf_tile(T11, t, t, S, E);       // (1,1): s_in[t] -> e_out[t]
        end
        run_route("l1", "s_in[3:0] > (0,0).LUT[t] > e_out[t] > SEAM(y=0) > (1,0).w_in[t] > n_out[t] > SEAM(x=1) > (1,1).s_in[t] > LUT[t] > e_out[7:4]",
                  "e_out[7:4]==s_in[3:0], other outputs 0", 0, 28);

        clear_all;
        for (t = 0; t < 4; t = t + 1) begin
            buf_tile(T10, t, t, S, W);       // (1,0): s_in[4+t] -> w_out[t]
            set_trk(T00, N, t, fwd(N, E));   // (0,0): n_out[t] <- e_in[t]
            buf_tile(T01, t, t, S, W);       // (0,1): s_in[t] -> w_out[t]
        end
        run_route("l2", "s_in[7:4] > (1,0).LUT[t] > w_out[t] > SEAM(y=0) > (0,0).e_in[t] > n_out[t] > SEAM(x=0) > (0,1).s_in[t] > LUT[t] > w_out[7:4]",
                  "w_out[7:4]==s_in[7:4], other outputs 0", 1, 20);

        clear_all;
        for (t = 0; t < 4; t = t + 1) begin
            buf_tile(T01, t, t, N, E);       // (0,1): n_in[t] -> e_out[t]
            set_trk(T11, S, t, fwd(S, W));   // (1,1): s_out[t] <- w_in[t]
            buf_tile(T10, t, t, N, E);       // (1,0): n_in[t] -> e_out[t]
        end
        run_route("l3", "n_in[3:0] > (0,1).LUT[t] > e_out[t] > SEAM(y=1) > (1,1).w_in[t] > s_out[t] > SEAM(x=1) > (1,0).n_in[t] > LUT[t] > e_out[3:0]",
                  "e_out[3:0]==n_in[3:0], other outputs 0", 2, 24);

        clear_all;
        for (t = 0; t < 4; t = t + 1) begin
            buf_tile(T11, t, t, N, W);       // (1,1): n_in[4+t] -> w_out[t]
            set_trk(T01, S, t, fwd(S, E));   // (0,1): s_out[t] <- e_in[t]
            buf_tile(T00, t, t, N, W);       // (0,0): n_in[t] -> w_out[t]
        end
        run_route("l4", "n_in[7:4] > (1,1).LUT[t] > w_out[t] > SEAM(y=1) > (0,1).e_in[t] > s_out[t] > SEAM(x=0) > (0,0).n_in[t] > LUT[t] > w_out[3:0]",
                  "w_out[3:0]==n_in[7:4], other outputs 0", 3, 16);

        // ---- three-seam route through all four tiles -----------------------
        clear_all;
        for (t = 0; t < 4; t = t + 1) begin
            buf_tile(T00, t, t, S, E);       // (0,0): s_in[t] -> e_out[t]
            set_trk(T10, N, t, fwd(N, W));   // (1,0): n_out[t] <- w_in[t]
            set_trk(T11, W, t, fwd(W, S));   // (1,1): w_out[t] <- s_in[t]
            buf_tile(T01, t, t, E, N);       // (0,1): e_in[t] -> n_out[t]
        end
        run_route("u", "s_in[3:0] > (0,0).LUT[t] > e_out[t] > SEAM(y=0) > (1,0).w_in[t] > n_out[t] > SEAM(x=1) > (1,1).s_in[t] > w_out[t] > SEAM(y=1) > (0,1).e_in[t] > LUT[t] > n_out[3:0]",
                  "n_out[3:0]==s_in[3:0], other outputs 0", 0, 8);

        // ---- reg_src: registered BEL output crosses a seam ------------------
        clear_all;
        set_lut(T00, 0, buf_pin(1), 1'b1);                     // (0,0) BEL A: registered buffer of pin 1
        for (k = 0; k < 4; k = k + 1) set_lutin(T00, 0, k, (k == 1) ? S : W);
        set_trk(T00, E, 1, 3);                                 // e_out[1] <- LA_O
        set_en(T00, 0, W);                                     // LA_EN <- w_in[0]
        set_sr(T00, S);                                        // reset <- s_in[0]
        buf_tile(T10, 1, 1, W, E);                             // (1,0): w_in[1] -> e_out[1]
        exp_q = 1'b0;
        for (i = 0; i < VEC; i = i + 1) begin
            @(negedge clk);
            rv = $random(seed);
            dat = rv[20];
            en  = rv[21];
            rst = rv[27:24] == 4'b0;
            s_in = {6'b0, dat, rst};
            w_in = {7'b0, en};
            n_in = 8'b0;
            e_in = 8'b0;
            exp_q = rst ? 1'b0 : (en ? dat : exp_q);
            @(posedge clk);
            #1;
            chk("reg_src", outs, place({7'b0, exp_q}, 25));
        end
        report("reg_src",
               "s_in[1] > (0,0).FF(A: EN<-w_in[0], reset<-s_in[0]) > e_out[1] > SEAM(y=0) > (1,0).w_in[1] > LUT(B) > e_out[1]",
               "e_out[1] == registered s_in[1] gated by w_in[0] and reset by s_in[0], other outputs 0", VEC, VEC);

        // ---- reg_en: clock enable crosses a seam ---------------------------
        clear_all;
        set_trk(T00, E, 1, fwd(E, S));                         // (0,0): e_out[1] <- s_in[1]
        set_lut(T10, 1, buf_pin(1), 1'b1);                     // (1,0) BEL B: registered buffer of pin 1
        for (k = 0; k < 4; k = k + 1) set_lutin(T10, 1, k, (k == 1) ? S : W);
        set_en(T10, 1, W);                                     // LB_EN <- w_in[1], across the seam
        set_sr(T10, S);                                        // reset <- s_in[4]
        set_trk(T10, E, 1, 4);                                 // e_out[1] <- LB_O
        exp_q = 1'b0;
        for (i = 0; i < VEC; i = i + 1) begin
            @(negedge clk);
            rv = $random(seed);
            dat = rv[20];
            en  = rv[21];
            rst = rv[27:24] == 4'b0;
            s_in = {2'b0, dat, rst, 2'b0, en, 1'b0};           // s_in[5] data, s_in[4] reset, s_in[1] enable
            w_in = 8'b0;
            n_in = 8'b0;
            e_in = 8'b0;
            exp_q = rst ? 1'b0 : (en ? dat : exp_q);
            @(posedge clk);
            #1;
            chk("reg_en", outs, place({7'b0, exp_q}, 25));
        end
        report("reg_en",
               "s_in[1] > (0,0).e_out[1] > SEAM(y=0) > (1,0).w_in[1] > J_EN_BEG1 > (1,0).FF(B) with s_in[5] data and s_in[4] reset > e_out[1]",
               "e_out[1] == registered s_in[5] gated by s_in[1] across the seam and reset by s_in[4], other outputs 0", VEC, VEC);

        if (fails == 0)
            $display("PASS: fabric_2x2 bitstream assembly: %0d routes, %0d checks, 0 failures", paths, checks);
        else
            $display("FAIL: fabric_2x2 bitstream assembly: %0d routes, %0d checks, %0d failures", paths, checks, fails);
        $finish;
    end

endmodule
