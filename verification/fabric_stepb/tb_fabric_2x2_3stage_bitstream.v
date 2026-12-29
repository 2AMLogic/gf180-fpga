// tb_fabric_2x2_3stage_bitstream.v
//
// Cycle-accurate bitstream-level bench for rtl/stepb/fabric_2x2_3stage.v, the
// 2x2 fabric of four three-stage tiles (ADR-0007, issue #386). RTL only: no
// timing. Bit positions of the 158-bit configuration are those of
// verification/fabric/tb_fabric_2x2_bitstream.v.
//
// Clocking. Vector n of the inputs is driven at a falling edge and differs from
// vector n-1 (redrawn after the route's masks until it does, and checked on
// every clock, warm-up included); the outputs are compared 1 ns later, before the rising
// edge that captures vector n. The reference model never looks inside the DUT:
// it counts STAGES = 3 clocks per BEL on a path and 0 for tracks and seams, so
// an output behind k BELs shows a function of vector n - 3k.
//
// Warm-up. The input and middle pipeline registers have no reset. For each
// route the first 3 * (deepest BEL count) vectors are not compared (BEL count 1
// for the routes with state); from then on all 32 boundary output bits are
// compared on every clock, with every output off the route expected to be 0.
//
// EN and SR. Every BEL output is registered, so each tile is programmed to read
// EN = 1 and SR = 0 from boundary tracks held at those values (`tie`).
//
// Routes:
//   ew    both E/W seams, both directions: two BELs forward, tracks back
//   ns    both N/S seams, both directions: two BELs forward, tracks back
//   u     three seams through all four tiles, BEL at each end
//   func  ((a & b) ^ c) ^ d over all four tiles, three BEL levels, with buffer
//         BELs balancing the shorter paths of c and d
//   ctl   registered BELs whose clock enable and reset cross an E/W seam (tile
//         (1,0)) and a N/S seam (tile (0,1))
//   loop  one inverting BEL fed back to itself around all four seams: each
//         value recurs through the feedback 3 clocks later, so the output
//         register holds 3 interleaved phases and may change on every clock
//
// Prints a CFG:/PATH: pair per route and a final PASS:/FAIL: verdict.

`timescale 1ns/1ps

module tb_fabric_2x2_3stage_bitstream;

    localparam T00 = 0, T10 = 1, T01 = 2, T11 = 3;   // tile x + 2*y
    localparam N = 0, E = 1, S = 2, W = 3;
    localparam STAGES = 3;                           // clocks per BEL
    localparam VEC = 64;                             // vectors per route
    localparam R_EW = 0, R_NS = 1, R_U = 2, R_FUNC = 3, R_CTL = 4, R_LOOP = 5;

    reg          clk = 1'b0;
    reg  [157:0] tcfg [0:3];
    wire [157:0] cfg00 = tcfg[T00];
    wire [157:0] cfg10 = tcfg[T10];
    wire [157:0] cfg01 = tcfg[T01];
    wire [157:0] cfg11 = tcfg[T11];
    reg  [7:0]   s_in, n_in, w_in, e_in;
    wire [7:0]   s_out, n_out, w_out, e_out;
    wire [31:0]  outs = {e_out, w_out, n_out, s_out};
    integer      seed = 32'h03860001;
    integer      checks = 0, fails = 0, paths = 0;

    // applied vectors and the model's registered-BEL state, by vector number
    reg [7:0] hs [0:VEC-1], hn [0:VEC-1], hw [0:VEC-1], he [0:VEC-1];
    reg       q0 [0:VEC-1], q1 [0:VEC-1];

    fabric_2x2_3stage dut (
        .clk(clk),
        .cfg_x0_y0(cfg00), .cfg_x1_y0(cfg10), .cfg_x0_y1(cfg01), .cfg_x1_y1(cfg11),
        .s_in(s_in), .s_out(s_out), .n_in(n_in), .n_out(n_out),
        .w_in(w_in), .w_out(w_out), .e_in(e_in), .e_out(e_out)
    );

    always #5 clk = ~clk;

    // --- per-tile configuration builders -----------------------------------
    task set_lut(input integer tl, input integer n, input [15:0] init);
        begin tcfg[tl][17*n +: 16] = init; end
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

    // every BEL of tile tl reads EN n from track n of edge `en`, and SR from
    // track 0 of edge `sr`
    task tie(input integer tl, input integer en, input integer sr);
        integer n;
        begin
            for (n = 0; n < 4; n = n + 1) set_en(tl, n, en);
            set_sr(tl, sr);
        end
    endtask

    // output-track driver code: edge `dout` takes the same-index input track of
    // edge `din` (the other edges in ascending order, `dout` skipped)
    function integer fwd(input integer dout, input integer din);
        fwd = (din > dout) ? din - 1 : din;
    endfunction
    // output-track driver code of BEL n
    function integer bel(input integer n);
        bel = 3 + n;
    endfunction

    function [15:0] buf_pin(input integer k);
        buf_pin = (k == 0) ? 16'hAAAA : (k == 1) ? 16'hCCCC : (k == 2) ? 16'hF0F0 : 16'hFF00;
    endfunction

    // BEL t of tile tl buffers its pin t, read from edge din, onto track t of dout
    task buf_tile(input integer tl, input integer t, input integer din, input integer dout);
        begin
            set_lut(tl, t, buf_pin(t));
            set_lutin(tl, t, t, din);
            set_trk(tl, dout, t, bel(t));
        end
    endtask

    // every output track and BEL to constant 0
    task clear_all;
        integer tl, d, t, n, k;
        begin
            for (tl = 0; tl < 4; tl = tl + 1) begin
                tcfg[tl] = 158'd0;
                for (d = 0; d < 4; d = d + 1)
                    for (t = 0; t < 4; t = t + 1) set_trk(tl, d, t, 7);
                for (n = 0; n < 4; n = n + 1) begin
                    set_lut(tl, n, 16'h0000);
                    for (k = 0; k < 4; k = k + 1) set_lutin(tl, n, k, N);
                end
                tie(tl, N, N);
            end
        end
    endtask

    // --- route configurations ------------------------------------------------
    task configure(input integer r);
        integer t;
        begin
            clear_all;
            case (r)
                R_EW: begin                              // w_in, e_in held at 1
                    for (t = 0; t < 4; t = t + 1) begin
                        buf_tile(T00, t, S, E);
                        buf_tile(T10, t, W, E);
                        set_trk(T10, W, t, fwd(W, S));
                        set_trk(T00, S, t, fwd(S, E));
                        buf_tile(T01, t, N, E);
                        buf_tile(T11, t, W, E);
                        set_trk(T11, W, t, fwd(W, N));
                        set_trk(T01, N, t, fwd(N, E));
                    end
                    tie(T00, W, N); tie(T10, E, N); tie(T01, W, S); tie(T11, E, S);
                end
                R_NS: begin                              // s_in, n_in held at 1
                    for (t = 0; t < 4; t = t + 1) begin
                        buf_tile(T00, t, W, N);
                        buf_tile(T01, t, S, W);
                        set_trk(T01, S, t, fwd(S, W));
                        set_trk(T00, S, t, fwd(S, N));
                        buf_tile(T10, t, E, N);
                        buf_tile(T11, t, S, E);
                        set_trk(T11, S, t, fwd(S, E));
                        set_trk(T10, S, t, fwd(S, N));
                    end
                    tie(T00, S, E); tie(T01, N, E); tie(T10, S, W); tie(T11, N, W);
                end
                R_U: begin                               // w_in held at 1
                    for (t = 0; t < 4; t = t + 1) begin
                        buf_tile(T00, t, S, E);
                        set_trk(T10, N, t, fwd(N, W));
                        set_trk(T11, W, t, fwd(W, S));
                        buf_tile(T01, t, E, N);
                    end
                    tie(T00, W, N); tie(T01, W, S);
                end
                R_FUNC: begin                            // w_in, e_in held at 1
                    // (0,0): g = a & b (s_in[0], s_in[3]); buffers for c, d
                    set_lut(T00, 0, 16'hAA00);
                    set_lutin(T00, 0, 0, S); set_lutin(T00, 0, 3, S);
                    set_trk(T00, E, 0, bel(0));
                    buf_tile(T00, 1, S, E);              // c = s_in[1]
                    buf_tile(T00, 2, S, N);              // d = s_in[2]
                    // (1,0): h = g ^ c, out north
                    set_lut(T10, 0, 16'h6666);
                    set_lutin(T10, 0, 0, W); set_lutin(T10, 0, 1, W);
                    set_trk(T10, N, 1, bel(0));
                    // (0,1): second buffer of d, out east
                    buf_tile(T01, 2, S, E);
                    // (1,1): h ^ d
                    set_lut(T11, 0, 16'h3C3C);
                    set_lutin(T11, 0, 1, S); set_lutin(T11, 0, 2, W);
                    set_trk(T11, E, 3, bel(0));
                    tie(T00, W, N); tie(T10, E, S); tie(T01, W, N); tie(T11, E, N);
                end
                R_CTL: begin
                    // across the E/W seam into (1,0) BEL B: reset w_in[0],
                    // enable s_in[1]; data s_in[5]; out e_out[1]
                    set_trk(T00, E, 0, fwd(E, W));
                    set_trk(T00, E, 1, fwd(E, S));
                    buf_tile(T10, 1, S, E);
                    tie(T10, W, W);
                    // across the N/S seam into (0,1) BEL C: reset s_in[0],
                    // enable s_in[2]; data w_in[6]; out w_out[6]
                    set_trk(T00, N, 0, fwd(N, S));
                    set_trk(T00, N, 2, fwd(N, S));
                    buf_tile(T01, 2, W, W);
                    tie(T01, S, S);
                end
                R_LOOP: begin                            // w_in[0] held at 1
                    set_lut(T00, 0, 16'h5555);           // ~pin0, from north
                    set_lutin(T00, 0, 0, N);
                    set_trk(T00, E, 0, bel(0));
                    set_trk(T00, W, 0, bel(0));          // observe
                    set_trk(T10, N, 0, fwd(N, W));
                    set_trk(T11, W, 0, fwd(W, S));
                    set_trk(T01, S, 0, fwd(S, E));
                    tie(T00, W, S);                      // reset s_in[0]
                end
            endcase
        end
    endtask

    // --- stimulus: vector n of route r --------------------------------------
    // one $random draw per bus, bits 16..23: the low bits have short periods
    task automatic rand8(output [7:0] v);
        begin v = $random(seed) >> 16; end
    endtask

    task automatic rare(output v);                       // 1 in 16
        reg [7:0] x;
        begin rand8(x); v = (x[3:0] == 4'b0); end
    endtask

    task drive(input integer r, input integer n);
        reg [7:0] s, nn, w, e;
        reg       r0, r1;
        integer   tries;
        reg       again;
        begin
            // redraw while the masked vector repeats the previous one; run()
            // fails the route if it still does
            tries = 0; again = 1'b1;
            while (again) begin
            rand8(s); rand8(nn); rand8(w); rand8(e);
            case (r)
                R_EW:   begin w = 8'hFF; e = 8'hFF; end
                R_NS:   begin s = 8'hFF; nn = 8'hFF; end
                R_U:    begin w = 8'hFF; end
                R_FUNC: begin w = 8'hFF; e = 8'hFF; s[7:4] = 4'b0; nn = 8'b0; end
                R_CTL:  begin
                    rare(r0); rare(r1);
                    if (n <= STAGES) begin r0 = 1'b1; r1 = 1'b1; end
                    w[0] = r0;
                    s[0] = r1;
                end
                R_LOOP: begin                    // only reset and EN matter;
                    rare(r0);                    // the unused inputs vary
                    s[0] = r0 || n <= STAGES;
                    w = 8'h01;
                end
            endcase
            tries = tries + 1;
            again = 1'b0;
            if (n != 0)
                again = ({s, nn, w, e} === {hs[n-1], hn[n-1], hw[n-1], he[n-1]}) && tries < 64;
            end
            s_in = s; n_in = nn; w_in = w; e_in = e;
            hs[n] = s; hn[n] = nn; hw[n] = w; he[n] = e;
        end
    endtask

    // --- reference model -----------------------------------------------------
    function integer depth(input integer r);             // deepest BEL count
        case (r)
            R_EW, R_NS, R_U: depth = 2;
            R_FUNC:          depth = 3;
            default:         depth = 1;
        endcase
    endfunction

    // expected boundary outputs while vector n is applied, n >= STAGES*depth(r)
    task model(input integer r, input integer n, output [31:0] x);
        integer m1, m2, m3;                              // vector 1, 2, 3 BELs ago
        begin
            m1 = n - STAGES; m2 = n - 2*STAGES; m3 = n - 3*STAGES;
            x = 32'b0;
            case (r)
                R_EW: begin
                    x[27:24] = hs[m2][3:0];              // e_out[3:0]
                    x[3:0]   = hs[n][7:4];               // s_out[3:0]
                    x[31:28] = hn[m2][3:0];              // e_out[7:4]
                    x[11:8]  = hn[n][7:4];               // n_out[3:0]
                end
                R_NS: begin
                    x[23:20] = hw[m2][3:0];              // w_out[7:4]
                    x[3:0]   = hw[n][7:4];               // s_out[3:0]
                    x[31:28] = he[m2][3:0];              // e_out[7:4]
                    x[7:4]   = he[n][7:4];               // s_out[7:4]
                end
                R_U: x[11:8] = hs[m2][3:0];              // n_out[3:0]
                R_FUNC: x[31] = ((hs[m3][0] & hs[m3][3]) ^ hs[m3][1]) ^ hs[m3][2];
                R_CTL: begin
                    // enable, reset and data act together, STAGES clocks later;
                    // a disabled register holds the previous clock's value
                    q0[n] = hw[m1][0] ? 1'b0 : hs[m1][1] ? hs[m1][5] : q0[n-1];
                    q1[n] = hs[m1][0] ? 1'b0 : hs[m1][2] ? hw[m1][6] : q1[n-1];
                    x[25] = q0[n];                       // e_out[1]
                    x[22] = q1[n];                       // w_out[6]
                end
                R_LOOP: begin
                    q0[n] = hs[m1][0] ? 1'b0 : ~q0[m1];
                    x[16] = q0[n];                       // w_out[0]
                end
            endcase
        end
    endtask

    task run(input integer r, input [8*8-1:0] id, input [8*400-1:0] route, input [8*200-1:0] expected);
        integer n, warm, nchk, nbad;
        reg [31:0] x;
        begin
            @(negedge clk);
            configure(r);
            warm = STAGES * depth(r);
            nchk = 0; nbad = 0;
            for (n = 0; n < VEC; n = n + 1) begin
                if (n != 0) @(negedge clk);
                drive(r, n);
                #1;
                if (n != 0 && {s_in, n_in, w_in, e_in} === {hs[n-1], hn[n-1], hw[n-1], he[n-1]}) begin
                    nbad = nbad + 1;
                    if (nbad <= 4) $display("FAIL: %0s vector=%0d repeats the previous input vector", id, n);
                end
                if (n >= warm) begin
                    model(r, n, x);
                    nchk = nchk + 1;
                    if (outs !== x) begin
                        nbad = nbad + 1;
                        if (nbad <= 4) $display("FAIL: %0s vector=%0d got=%h exp=%h", id, n, outs, x);
                    end
                end
            end
            paths = paths + 1;
            checks = checks + nchk;
            fails = fails + nbad;
            $display("CFG: id=%0s t00=%040x t10=%040x t01=%040x t11=%040x", id, tcfg[T00], tcfg[T10], tcfg[T01], tcfg[T11]);
            $display("PATH: id=%0s route=\"%0s\" expect=\"%0s\" warmup=%0d checks=%0d mismatches=%0d",
                     id, route, expected, warm, nchk, nbad);
        end
    endtask

    initial begin
        s_in = 8'b0; n_in = 8'b0; w_in = 8'b0; e_in = 8'b0;
        run(R_EW, "ew",
            "s_in[3:0] > (0,0).LUT > SEAM(y=0) > (1,0).LUT > e_out[3:0]; s_in[7:4] > (1,0) > SEAM(y=0) > (0,0) > s_out[3:0]; n_in[3:0] > (0,1).LUT > SEAM(y=1) > (1,1).LUT > e_out[7:4]; n_in[7:4] > (1,1) > SEAM(y=1) > (0,1) > n_out[3:0]",
            "BEL routes delayed 6 clocks, track routes delayed 0, other outputs 0");
        run(R_NS, "ns",
            "w_in[3:0] > (0,0).LUT > SEAM(x=0) > (0,1).LUT > w_out[7:4]; w_in[7:4] > (0,1) > SEAM(x=0) > (0,0) > s_out[3:0]; e_in[3:0] > (1,0).LUT > SEAM(x=1) > (1,1).LUT > e_out[7:4]; e_in[7:4] > (1,1) > SEAM(x=1) > (1,0) > s_out[7:4]",
            "BEL routes delayed 6 clocks, track routes delayed 0, other outputs 0");
        run(R_U, "u",
            "s_in[3:0] > (0,0).LUT > SEAM(y=0) > (1,0) > SEAM(x=1) > (1,1) > SEAM(y=1) > (0,1).LUT > n_out[3:0]",
            "n_out[3:0] == s_in[3:0] delayed 6 clocks, other outputs 0");
        run(R_FUNC, "func",
            "a=s_in[0], b=s_in[3] > (0,0).AND > SEAM(y=0) > (1,0).XOR; c=s_in[1] > (0,0).BUF > SEAM(y=0) > (1,0).XOR > SEAM(x=1) > (1,1).XOR; d=s_in[2] > (0,0).BUF > SEAM(x=0) > (0,1).BUF > SEAM(y=1) > (1,1).XOR > e_out[7]",
            "e_out[7] == ((a & b) ^ c) ^ d, all delayed 9 clocks, other outputs 0");
        run(R_CTL, "ctl",
            "reset w_in[0] and enable s_in[1] > (0,0) > SEAM(y=0) > (1,0).FF(data s_in[5]) > e_out[1]; reset s_in[0] and enable s_in[2] > (0,0) > SEAM(x=0) > (0,1).FF(data w_in[6]) > w_out[6]",
            "each output registered, enable/reset/data applied together 3 clocks earlier, other outputs 0");
        run(R_LOOP, "loop",
            "(0,0).INV > SEAM(y=0) > (1,0) > SEAM(x=1) > (1,1) > SEAM(y=1) > (0,1) > SEAM(x=0) > (0,0).INV; (0,0).INV > w_out[0]; reset s_in[0]",
            "w_out[0](n) == reset(n-3) ? 0 : ~w_out[0](n-3), other outputs 0");

        if (fails == 0)
            $display("PASS: fabric_2x2_3stage cycle-accurate bitstream bench: %0d routes, %0d clocks compared, 0 mismatches", paths, checks);
        else
            $display("FAIL: fabric_2x2_3stage cycle-accurate bitstream bench: %0d routes, %0d clocks compared, %0d mismatches", paths, checks, fails);
        $finish;
    end

endmodule
