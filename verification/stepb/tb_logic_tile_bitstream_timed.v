// Copy of verification/stepa/tb_logic_tile_2stage_bitstream.v whose clock,
// input-launch and output-sample times are plusargs (issue #407). It is a copy
// because measurements/item7-stepb/inputs.sha256 pins the shared bench byte for
// byte. The designs, oracles, checks, mutations and verdicts are the shared
// bench's. verification/stepb/test_timed_bench.py checks that without the
// plusargs this file drives and prints exactly what the shared bench does.
//
//   +clk_half_ns=H   half period (default 5)
//   +launch_ns=L     change cfg, pads, unused tracks and `flush` L after a
//                    rising edge (default: 1 ns before the next rising edge)
//   +sample_ns=S     with +launch_ns: compare outputs S before a rising edge
//
// With +launch_ns every rising edge is 2H after the last. Each group of input
// changes waits for the next edge, so that edge captures the previous, settled
// inputs once more; the back-to-back register test still applies one vector per
// clock. The `TIMING:` lines report times measured on the signals (see
// "timing monitor"), in both modes.
//
// For the ADR-0007 Step A and Step B tiles, the stamped FABulous streams, config map and
// wiring manifests of verification/common/bitstream/ are loaded into the
// revised tile and the mapped designs are exercised with the revised cycle
// semantics. Adapted from the stamped verification/common/
// tb_logic_tile_bitstream.v (sky130-fpga 3af524c, reuse.lock.json), which
// stays unmodified; the loader, the manifest / map readers and the harness
// network below are that bench's, verbatim apart from the DUT instance and
// the tie track. Bench tables live in verification/stepa/ and verification/stepb/.
//
// What changed against the stamped bench, and why:
//
//   1. Both DUTs have the same ports and 158-bit cfg layout, so
//      the stamped streams load unchanged (the loader is untouched).
//   2. Each BEL takes BEL_CYCLES rising edges: two for Step A and three
//      for Step B. After a vector changes, even the shortest BEL path must
//      hold its previous value during the first BEL_CYCLES-1 edges. Settle
//      BEL_CYCLES*depth edges to compare the whole mapped design.
//   3. Control inputs of combinational BELs. The stamped mapping
//      programs some used BELs as combinational (reg_sel, cfg[17*i+16],
//      = 0) and leaves their EN, and SR when no used BEL is registered,
//      wherever the reset select fields point, because the stamped tile
//      ignores EN and SR when reg_sel = 0. On either pipelined tile every
//      BEL output is registered, so such a BEL needs EN = 1 and, without
//      a registered BEL, SR = 0: the harness holds the input track the
//      select reads at that value (tin_kind 3 / 4: harness constants,
//      never `unused` tracks, and never a track a used BEL reads). Where
//      the stamped select points at a routed or read track, the bench
//      re-targets it (EN: cfg[151+2i:150+2i]; SR: cfg[149:148]) to a
//      qualifying track and reports the patched bits. This is the
//      mapping change the mandatory register requires; the G1 tile has
//      no constant source for it, so it is modelled in the harness and
//      printed per tie (`TIE:` lines), never applied silently.
//   4. Back-to-back enable checks (regbel). The reference model of the
//      single registered BEL is cycle-accurate -- the output register sees
//      the enable, reset and LUT inputs captured together -- and is
//      driven one vector per clock, so EN changes between consecutive cycles.
//      A tile whose bel_en reaches the output register one cycle early
//      fails it.
//   5. Mutation rule. The stamped bench also flips reg_sel of every used BEL
//      and requires every flip to be detected. reg_sel has no effect on this
//      tile (the output register is mandatory), so that flip is dropped,
//      named, counted in the verdict and justified here; the routing-select
//      flips and the LUT flips are unchanged.
//   6. +design=blinky is not adapted: the stamp holds no blinky stream, and
//      a feedback design on this tile needs its EN tied like any other
//      combinational mapping, which is mapper work (ADR-0007 adoption).
//
// Inputs (plusargs): +bin= +map= +wiring= +design=comb|reg|quad4|casc2|fan4|
// casc_fan|regcasc|regbel [+mutate] [+verbose], as the stamped bench.
`timescale 1ns/1ps

`ifdef STEPB_TILE
module tb_logic_tile_3stage_bitstream;
    localparam BEL_CYCLES = 3;
`else
module tb_logic_tile_2stage_bitstream;
    localparam BEL_CYCLES = 2;
`endif

    // ---------------------------------------------------------------- DUT
    reg          clk = 1'b0;
    reg  [157:0] cfg = 158'b0;
    reg  [15:0]  tin;           // tin[4*dir + idx], dir: 0=N 1=E 2=S 3=W
    wire [15:0]  tout;

`ifdef STEPB_TILE
    logic_tile_routed_3stage dut (
`else
    logic_tile_routed_2stage dut (
`endif
        .clk(clk), .cfg(cfg),
        .n_in(tin[3:0]),  .e_in(tin[7:4]),  .s_in(tin[11:8]),  .w_in(tin[15:12]),
        .n_out(tout[3:0]), .e_out(tout[7:4]), .s_out(tout[11:8]), .w_out(tout[15:12])
    );

    // ----------------------------------------------------------- bookkeeping
    integer checks = 0;
    integer cur_fail = 0;       // failures in the current run (mutation runs reset it)
    integer fails = 0;          // real failures
    reg     verbose = 1'b0;
    integer npatch = 0;          // control select fields the bench re-targeted
    integer ndrop = 0;           // reg_sel flips dropped by name

    task chk(input cond, input [8*48-1:0] what);
        begin
            checks = checks + 1;
            note(6);
            if (!cond) begin
                cur_fail = cur_fail + 1;
                if (verbose) $display("  mismatch: %0s @%0t", what, $time);
            end
        end
    endtask

    // ------------------------------------------------------- stimulus timing
    real clk_half = 5.0, launch_dly = 0.0, sample_lead = 0.0;
    reg  timed = 1'b0;          // +launch_ns given
    reg  launched = 1'b0;       // timed: inputs may change now (launch_dly after an edge)

    // Call before changing any DUT input. Timed: go to launch_dly after the
    // next rising edge, unless already there. Default: no time passes.
    task launch;
        begin
            if (timed && !launched) begin
                #(sample_lead); clk = 1'b1; #(launch_dly);
                launched = 1'b1;
            end
        end
    endtask

    // Call after changing DUT inputs. Timed: finish the cycle up to the sample
    // point. Default: the shared bench's 1 ns.
    task lead;
        begin
            if (timed) begin
                #(clk_half - launch_dly); clk = 1'b0; #(clk_half - sample_lead);
                launched = 1'b0;
            end else #1;
        end
    endtask

    // -------------------------------------------------------- timing monitor
    // Measured on clk, the harness inputs and the chk calls, not derived from
    // the settings. Classes: 0 data pads, 1 enable pad, 2 reset pad,
    // 3 unused tracks, 4 cfg, 5 flush, 6 output samples. `after` is the time
    // since the last rising edge, `before` the time to the next one.
    localparam NCLS = 7;
    integer  cls, n_edges = 0;
    integer  n_cls [0:NCLS-1], n_after [0:NCLS-1];
    realtime t_edge, gap_min, gap_max, t_cls [0:NCLS-1];
    realtime after_min [0:NCLS-1], after_max [0:NCLS-1];
    realtime before_min [0:NCLS-1], before_max [0:NCLS-1];
    reg      pending [0:NCLS-1];
    initial for (cls = 0; cls < NCLS; cls = cls + 1) begin
        n_cls[cls] = 0; n_after[cls] = 0; pending[cls] = 1'b0;
    end

    task note(input integer c);
        realtime d;
        begin
            if (n_edges > 0) begin      // no `after` for changes at time 0
                d = $realtime - t_edge;
                if (n_after[c] == 0 || d < after_min[c]) after_min[c] = d;
                if (n_after[c] == 0 || d > after_max[c]) after_max[c] = d;
                n_after[c] = n_after[c] + 1;
            end
            // several changes before one edge: keep the last (the shortest lead)
            t_cls[c] = $realtime; pending[c] = 1'b1;
        end
    endtask

    integer  ec;
    realtime ed;
    always @(posedge clk) begin
        if (n_edges > 0) begin
            ed = $realtime - t_edge;
            if (n_edges == 1 || ed < gap_min) gap_min = ed;
            if (n_edges == 1 || ed > gap_max) gap_max = ed;
        end
        for (ec = 0; ec < NCLS; ec = ec + 1)
            if (pending[ec]) begin
                ed = $realtime - t_cls[ec];
                if (n_cls[ec] == 0 || ed < before_min[ec]) before_min[ec] = ed;
                if (n_cls[ec] == 0 || ed > before_max[ec]) before_max[ec] = ed;
                n_cls[ec] = n_cls[ec] + 1;
                pending[ec] = 1'b0;
            end
        t_edge = $realtime; n_edges = n_edges + 1;
    end

    task report_class(input [8*8-1:0] name, input integer c);
        if (n_cls[c] > 0) begin
            $write("TIMING: %0s n=%0d", name, n_cls[c]);
            if (n_after[c] > 0) $write(" after=%.3f..%.3f", after_min[c], after_max[c]);
            $display(" before=%.3f..%.3f", before_min[c], before_max[c]);
        end
    endtask

    task report_timing;
        begin
            $display("TIMING: edges n=%0d gap=%.3f..%.3f", n_edges, gap_min, gap_max);
            report_class("data", 0);   report_class("enable", 1); report_class("reset", 2);
            report_class("unused", 3); report_class("cfg", 4);    report_class("flush", 5);
            report_class("sample", 6);
        end
    endtask

    // ------------------------------------------------------------- plusargs
    reg [8*256-1:0] f_bin, f_map, f_wire;
    reg [8*8-1:0]   design_name;
    reg             is_comb, do_mutate, expect_reject;
    integer         depth = 1;   // BELs on the longest pad-to-pad path of the design

    // ------------------------------------------------- FABulous stream format
    localparam CFG_N = 158;
    localparam FBITS = 32, NFR = 20, SELW = 5, DESYNC_BIT = 20;
    localparam [159:0] SYNC = 160'h00AAFF01000000010000000000000000FAB0FAB1;

    // ------------------------------------------------- manifest / wiring state
    integer grid_cols, grid_rows, lx, ly;
    // input-track source: 0 = unused (harness constant/random), 1 = pad slot, 2 = loopback from an output track,
    // 3 = harness tie at 1, 4 = tie at 0 (the EN / SR of BELs the stamped mapping programs as
    // combinational; see tie_controls)
    integer tin_kind [0:15];
    integer tin_arg  [0:15];
    integer out_track [0:7];      // output slot -> logic output track (-1 = unwired)
    reg [7:0] slot_wired_in;
    reg [7:0] slot_wired_out;
    integer nbel, nsel;
    integer bel_list [0:3];
    integer sel_list [0:127];
    integer n_loops;

    // input pad slots / output pad slots (port names)
    function integer in_slot(input [8*8-1:0] nm);
        begin
            in_slot = (nm == "a") ? 0 : (nm == "b") ? 1 : (nm == "c") ? 2 :
                      (nm == "d") ? 3 : (nm == "en") ? 4 : (nm == "rst") ? 5 :
                      (nm == "e") ? 6 : (nm == "f") ? 7 : -1;
        end
    endfunction
    function integer out_slot(input [8*8-1:0] nm);
        begin
            out_slot = (nm == "y") ? 0 : (nm == "w") ? 1 : (nm == "q") ? 2 :
                       (nm == "v") ? 3 : (nm == "z") ? 4 : -1;
        end
    endfunction

    reg [7:0] pad_in;             // harness values driven on the input pads
    reg [15:0] unused;            // harness value on input tracks nothing is routed to

    // input track network: pad / CAP loopback / tie / unused
    integer t;
    // The CAP loopback carries a 100 ps transport delay (issue #115): a perturbed
    // configuration can close a combinational cycle through the loopbacks, which
    // with zero delay never advances simulation time (the run would hang). With
    // the delay a cycle oscillates in simulated time and the checks see it.
    // `flush` forces the loopbacks to 0 (see flush_loops).
    reg flush = 1'b0;
    always @(pad_in or tout or unused or flush) begin
        for (t = 0; t < 16; t = t + 1)
            case (tin_kind[t])
                1:       tin[t] = pad_in[tin_arg[t]];
                2:       tin[t] <= #0.1 (flush ? 1'b0 : tout[tin_arg[t]]);
                3:       tin[t] = 1'b1;
                4:       tin[t] = 1'b0;
                default: tin[t] = unused[t];
            endcase
    end

    // timing monitor: input changes by class
    always @(pad_in[0] or pad_in[1] or pad_in[2] or pad_in[3] or pad_in[6] or pad_in[7]) note(0);
    always @(pad_in[4]) note(1);
    always @(pad_in[5]) note(2);
    always @(unused) note(3);
    always @(cfg) note(4);
    always @(flush) note(5);

    function pad_out(input integer slot);
        begin pad_out = tout[out_track[slot]]; end
    endfunction

    // ------------------------------------------------------------ the loader
    reg [8*80-1:0] reject_reason;
    reg            load_ok;
    integer cb_pos [0:CFG_N-1];
    reg [31:0] mapped_mask [0:NFR-1];
    reg [31:0] logic_frame [0:NFR-1];
    reg        seen_frame  [0:(8*NFR)-1];
    integer    fd, c0;

    task rd_word(output [31:0] w, output ok);
        integer i, b;
        begin
            w = 0; ok = 1'b1;
            for (i = 0; i < FBITS/8; i = i + 1) begin
                b = $fgetc(fd);
                if (b < 0) ok = 1'b0;
                else w = {w[23:0], b[7:0]};
            end
        end
    endtask

    task reject(input [8*80-1:0] why);
        begin
            if (load_ok) reject_reason = why;
            load_ok = 1'b0;
        end
    endtask

    task load_bitstream;
        reg [31:0] w, fw;
        reg ok;
        integer i, col, frame, nframes, row, order, strobe_pop, done;
        reg [FBITS-NFR-SELW-1:0] reserved;
        reg [NFR-1:0] strobe;
        reg [159:0] hdr;
        integer b;
        begin
            load_ok = 1'b1; reject_reason = "";
            for (i = 0; i < NFR; i = i + 1) logic_frame[i] = 32'b0;
            for (i = 0; i < 8*NFR; i = i + 1) seen_frame[i] = 1'b0;
            fd = $fopen(f_bin, "rb");
            if (fd == 0) begin reject("cannot open bitstream"); disable load_bitstream; end
            // sync header
            hdr = 0;
            for (i = 0; i < 20; i = i + 1) begin
                b = $fgetc(fd);
                if (b < 0) begin reject("truncated sync header"); i = 99; end
                else hdr = {hdr[151:0], b[7:0]};
            end
            if (load_ok && hdr !== SYNC) reject("bad sync header");
            nframes = 0; done = 0;
            while (load_ok && !done) begin
                rd_word(w, ok);
                if (!ok) reject("truncated: no desync word");
                else if (w[DESYNC_BIT] && w[FBITS-1:FBITS-SELW] == 0 && w[NFR-1:0] == 0) begin
                    if (w !== (32'b1 << DESYNC_BIT)) reject("malformed desync word");
                    done = 1;
                end else begin
                    col = w[FBITS-1:FBITS-SELW];
                    reserved = w[FBITS-SELW-1:NFR];
                    strobe = w[NFR-1:0];
                    strobe_pop = 0;
                    for (i = 0; i < NFR; i = i + 1) if (strobe[i]) begin strobe_pop = strobe_pop + 1; frame = i; end
                    if (reserved != 0 || strobe_pop != 1 || col >= grid_cols) begin
                        reject("invalid frame-select word");
                    end else if (seen_frame[col*NFR + frame]) begin
                        reject("duplicate frame");
                    end else begin
                        seen_frame[col*NFR + frame] = 1'b1;
                        nframes = nframes + 1;
                        // interior rows, Y descending: row index grid_rows-2 .. 1
                        for (order = 0; order < grid_rows - 2; order = order + 1) begin
                            rd_word(fw, ok);
                            if (!ok) reject("truncated frame data");
                            else if (col == lx && (grid_rows - 2 - order) == ly) begin
                                logic_frame[frame] = fw;
                            end else if (fw != 0) begin
                                reject("data for a tile without config bits");
                            end
                        end
                    end
                end
            end
            if (load_ok) begin
                if ($fgetc(fd) >= 0) reject("trailing data after desync");
                if (nframes != grid_cols * NFR) reject("incomplete frame set");
            end
            $fclose(fd);
            // frame bits -> cfg through the generated ConfigMem map
            if (load_ok) begin
                for (i = 0; i < NFR; i = i + 1)
                    if ((logic_frame[i] & ~mapped_mask[i]) != 0) reject("set bit at an unmapped frame position");
            end
            if (load_ok)
                for (i = 0; i < CFG_N; i = i + 1)
                    cfg[i] = logic_frame[cb_pos[i] / FBITS][cb_pos[i] % FBITS];
        end
    endtask

    // -------------------------------------------------- manifest / map readers
    task read_map;
        integer i, cb, pos, r;
        begin
            for (i = 0; i < NFR; i = i + 1) mapped_mask[i] = 32'b0;
            for (i = 0; i < CFG_N; i = i + 1) cb_pos[i] = -1;
            fd = $fopen(f_map, "r");
            if (fd == 0) begin $display("FAIL: %m: cannot open map"); $finish; end
            r = $fscanf(fd, "%d %d", cb, pos);
            while (r == 2) begin
                cb_pos[cb] = pos;
                mapped_mask[pos / FBITS][pos % FBITS] = 1'b1;
                r = $fscanf(fd, "%d %d", cb, pos);
            end
            $fclose(fd);
            for (i = 0; i < CFG_N; i = i + 1)
                if (cb_pos[i] < 0) begin $display("FAIL: %m: map misses cfg bit %0d", i); $finish; end
        end
    endtask

    task read_manifest;
        reg [8*8-1:0] kw, nm;
        integer d, k, a, b, s, r, ok_all, i, end_seen;
        begin
            for (i = 0; i < 16; i = i + 1) begin tin_kind[i] = 0; tin_arg[i] = 0; end
            for (i = 0; i < 8; i = i + 1) out_track[i] = -1;
            slot_wired_in = 0; slot_wired_out = 0; nbel = 0; nsel = 0; n_loops = 0;
            ok_all = 1; end_seen = 0;
            fd = $fopen(f_wire, "r");
            if (fd == 0) begin $display("FAIL: %m: cannot open wiring manifest"); $finish; end
            r = $fscanf(fd, "%s", kw);
            while (r == 1 && !end_seen) begin
                if (kw == "GRID") r = $fscanf(fd, "%d %d", grid_cols, grid_rows);
                else if (kw == "TILE") r = $fscanf(fd, "%d %d", lx, ly);
                else if (kw == "IN") begin
                    r = $fscanf(fd, "%s %d %d", nm, d, k);
                    s = in_slot(nm);
                    if (s < 0 || tin_kind[4*d + k] != 0) ok_all = 0;
                    else begin tin_kind[4*d + k] = 1; tin_arg[4*d + k] = s; slot_wired_in[s] = 1'b1; end
                end else if (kw == "OUT") begin
                    r = $fscanf(fd, "%s %d %d", nm, d, k);
                    s = out_slot(nm);
                    if (s < 0) ok_all = 0;
                    else begin out_track[s] = 4*d + k; slot_wired_out[s] = 1'b1; end
                end else if (kw == "LOOP") begin
                    // logic output track (a,b) -> CAP loopback -> logic input track (c,d)
                    r = $fscanf(fd, "%d %d %d %d", a, b, d, k);
                    if (tin_kind[4*d + k] != 0) ok_all = 0;
                    else begin tin_kind[4*d + k] = 2; tin_arg[4*d + k] = 4*a + b; end
                    n_loops = n_loops + 1;
                end else if (kw == "BEL") begin r = $fscanf(fd, "%d", a); bel_list[nbel] = a; nbel = nbel + 1; end
                else if (kw == "SEL") begin r = $fscanf(fd, "%d", a); sel_list[nsel] = a; nsel = nsel + 1; end
                else if (kw == "END") end_seen = 1;
                else ok_all = 0;
                if (!end_seen) r = $fscanf(fd, "%s", kw);
            end
            $fclose(fd);
            if (!ok_all || !end_seen) begin $display("FAIL: %m: bad wiring manifest"); $finish; end
        end
    endtask

    // ------------------------------------------------------ harness utilities
    // Between perturbations: restore the loaded configuration (with its EN ties:
    // clean_cfg is taken after tie_controls) and break any X (or stale value) a
    // perturbed configuration left circulating in the track network -- a perturbed
    // select can close a combinational cycle through the CAP loopbacks. No cycle of
    // this tile passes through a BEL (every BEL output is registered). A settle
    // with the loopbacks at 0 lets every enabled output register capture a known
    // value (one clock loads the input registers, the next the output registers):
    // a BEL whose unused LUT input is the loopback of its own output would
    // otherwise index its truth table with an X, alternating with its own X
    // output forever (on the stamped tile the same loop holds an X once one
    // enters it).
    reg [157:0] clean_cfg;
    task flush_loops;
        begin
            launch;
            cfg = clean_cfg;
            apply_cfg;
            flush = 1'b1; lead; settle; launch; flush = 1'b0; lead;
        end
    endtask

    // Timed: from one sample point to the next.
    task pulse;
        begin
            if (timed) #(sample_lead);
            clk = 1'b1; #(clk_half); clk = 1'b0;
            #(clk_half - sample_lead);
        end
    endtask


    // ------------------------------------------------- pipeline harness
    // `settle` clocks the tile BEL_CYCLES*depth times: after it, every register of the
    // longest pad-to-pad path holds the values of the pads as they were set.
    task settle;
        integer k;
        begin
            for (k = 0; k < BEL_CYCLES*depth; k = k + 1) pulse;
        end
    endtask

    // Finish the settle after the first BEL reaches its penultimate edge.
    task settle_rest;
        integer k;
        begin
            for (k = BEL_CYCLES-1; k < BEL_CYCLES*depth; k = k + 1) pulse;
        end
    endtask

    // Control inputs of combinational BELs (header, item 3). The stamped
    // mapping programs some used BELs as combinational (reg_sel = 0) and
    // leaves their control inputs wherever the reset select fields point,
    // because the stamped tile ignores EN and SR when reg_sel = 0. On the
    // pipelined tiles every BEL output is registered:
    //   - such a BEL needs EN = 1. BEL b's EN comes from J_EN_BEGb: track b
    //     of one edge, chosen by cfg[151+2b:150+2b] (0=N 1=E 2=S 3=W).
    //   - if no used BEL is registered, SR (shared by the four BELs,
    //     J_SR_BEG0: track 0 of one edge, cfg[149:148]) must be 0.
    // The harness holds the selected input track at that value (tin_kind 3
    // and 4: harness constants, not `unused` tracks). A tie track is never a
    // track the stamped routing uses and, where the matrix leaves a choice,
    // never one a used BEL reads: the LUT inputs the mapping leaves on their
    // reset select still vary with the `unused` environment, which is what
    // makes a single LUT-bit flip observable. When every candidate track is
    // read (casc_fan: four BELs, every track 0 read), the tie takes the first
    // unrouted one; the corpus mutation inverts whole truth tables, which a
    // fixed don't-care input cannot mask. Where the stamped select points
    // elsewhere, it is re-targeted to the first qualifying track and the
    // patched bits are printed.
    reg observed [0:15];
    reg any_registered;
    integer ntie_hi, ntie_lo;

    // first of the n tracks base, base+step, ... that is unrouted and, with
    // `strict`, unobserved; -1 when there is none
    function integer pick_track(input integer n, input integer base, input integer step, input integer strict);
        integer f, trk;
        begin
            pick_track = -1;
            for (f = 0; f < n && pick_track < 0; f = f + 1) begin
                trk = base + step*f;
                if (tin_kind[trk] == 0 && (!strict || !observed[trk])) pick_track = trk;
            end
        end
    endfunction

    task tie_controls;
        integer i, b, k, sel, trk, cand;
        begin
            for (i = 0; i < 16; i = i + 1) observed[i] = 1'b0;
            any_registered = 1'b0;
            for (i = 0; i < nbel; i = i + 1) begin
                b = bel_list[i];
                if (cfg[17*b + 16]) any_registered = 1'b1;
                for (k = 0; k < 4; k = k + 1) begin       // Lx_Ik: cfg[117+8b+2k : 116+8b+2k]
                    sel = cfg[116 + 8*b + 2*k] | (cfg[117 + 8*b + 2*k] << 1);
                    observed[4*sel + k] = 1'b1;
                end
            end
            sel = cfg[148] | (cfg[149] << 1);              // J_SR_BEG0 reads track 0 of edge `sel`
            observed[4*sel] = 1'b1;
            ntie_hi = 0; ntie_lo = 0;
            if (!any_registered) begin
                trk = 4*sel;
                if (tin_kind[trk] != 0 || observed[trk]) begin
                    cand = pick_track(4, 0, 4, 1);        // N0, E0, S0, W0, unread first
                    if (cand < 0) cand = pick_track(4, 0, 4, 0);
                    if (cand < 0) begin
                        $display("FAIL: %m: no unused input track to tie SR low"); $finish;
                    end
                    cfg[148] = (cand / 4) % 2; cfg[149] = (cand / 4) / 2;
                    trk = cand; npatch = npatch + 1;
                    $display("TIE: no used BEL is registered; SR select cfg[149:148] re-targeted (patched) to input track %0d, held at 0", trk);
                end else
                    $display("TIE: no used BEL is registered; the SR input track %0d is held at 0", trk);
                tin_kind[trk] = 4;
                ntie_lo = ntie_lo + 1;
                observed[trk] = 1'b1;
            end
            for (i = 0; i < nbel; i = i + 1) begin
                b = bel_list[i];
                if (cfg[17*b + 16]) continue;
                sel = cfg[150 + 2*b] | (cfg[151 + 2*b] << 1);
                trk = 4*sel + b;
                if (tin_kind[trk] != 0 || observed[trk]) begin
                    cand = pick_track(4, b, 4, 1);        // Nb, Eb, Sb, Wb, unread first
                    if (cand < 0) cand = pick_track(4, b, 4, 0);
                    if (cand < 0) begin
                        $display("FAIL: %m: no unused input track to tie the EN of BEL %0d", b); $finish;
                    end
                    cfg[150 + 2*b] = (cand / 4) % 2; cfg[151 + 2*b] = (cand / 4) / 2;
                    trk = cand; npatch = npatch + 1;
                    $display("TIE: BEL %0d is combinational in the stamped mapping (cfg[%0d] = 0); its EN select cfg[%0d:%0d] re-targeted (patched) to input track %0d, held at 1",
                             b, 17*b + 16, 151 + 2*b, 150 + 2*b, trk);
                end else
                    $display("TIE: BEL %0d is combinational in the stamped mapping (cfg[%0d] = 0); its EN input track %0d is held at 1",
                             b, 17*b + 16, trk);
                tin_kind[trk] = 3;
                ntie_hi = ntie_hi + 1;
                observed[trk] = 1'b1;
            end
            // a settle with the loopbacks forced to 0: every enabled output
            // register captures a known value before the loopbacks are released
            launch; flush = 1'b1; lead; settle; launch; flush = 1'b0; lead;
        end
    endtask

    // Bring the DUT to the configuration in `cfg` (its cfg port is driven directly).
    task apply_cfg;
        begin
        end
    endtask

    // ------------------------------------------- oracle 1: combinational design
    //   y = a ^ b ^ c ^ d        w = a & b & c
    // A pad that enters a later BEL in a cascade can reach the output sooner
    // than BEL_CYCLES*depth. Check the hold interval of the shortest BEL path.
    task run_comb;
        integer v;
        reg a, b, c, d;
        reg [1:0] prev, got;
        begin
            prev = 2'b0;
            for (v = 0; v < 16; v = v + 1) begin
                {d, c, b, a} = v[3:0];
                launch;
                pad_in[0] = a; pad_in[1] = b; pad_in[2] = c; pad_in[3] = d;
                lead;
                repeat (BEL_CYCLES-1) begin
                    pulse;
                    if (v > 0) begin
                        got = {pad_out(1), pad_out(0)};
                        chk(got === prev, "outputs still previous before BEL capture");
                    end
                end
                settle_rest;
                chk(pad_out(0) === (a ^ b ^ c ^ d), "y = a^b^c^d");
                chk(pad_out(1) === (a & b & c),     "w = a&b&c");
                prev = {(a & b & c), (a ^ b ^ c ^ d)};
            end
        end
    endtask

    // ------------------------------------------- oracle 2: registered design
    //   @(posedge clk)  q <= rst ? 0 : (en ? a^b^c : q)
    // (top_reg: a combinational BEL a^b^c feeds the registered BEL through a
    // loopback; on this tile both are registered, depth 2.)
    task run_reg;
        integer s, v, i;
        reg a, b, c, en, rst, expect_q, refq;
        begin
            // exhaustive: both starting states x all 32 (rst,en,c,b,a) vectors
            for (s = 0; s < 2; s = s + 1)
                for (v = 0; v < 32; v = v + 1) begin
                    // establish state s through the programmed fabric
                    launch;
                    if (s == 0) begin
                        pad_in[0] = 1; pad_in[1] = 1; pad_in[2] = 1; pad_in[4] = 0; pad_in[5] = 1;
                    end else begin
                        pad_in[0] = 1; pad_in[1] = 1; pad_in[2] = 1; pad_in[4] = 1; pad_in[5] = 0;
                    end
                    lead; settle;
                    chk(pad_out(2) === s[0], "established state");
                    {rst, en, c, b, a} = v[4:0];
                    launch;
                    pad_in[0] = a; pad_in[1] = b; pad_in[2] = c; pad_in[4] = en; pad_in[5] = rst;
                    lead;
                    chk(pad_out(2) === s[0], "q holds until the clock edge");
                    repeat (BEL_CYCLES-1) begin
                        pulse;
                        chk(pad_out(2) === s[0], "q holds before BEL capture");
                    end
                    settle_rest;
                    expect_q = rst ? 1'b0 : en ? (a ^ b ^ c) : s[0];
                    chk(pad_out(2) === expect_q, "q after the pipeline fills");
                end
            // directed narrative: capture, hold, reset (en=0), capture, reset (en=1 wins)
            launch; pad_in[5] = 1; pad_in[4] = 0; lead; settle;
            chk(pad_out(2) === 1'b0, "seq: reset");
            launch; pad_in[5] = 0; pad_in[4] = 1; pad_in[0] = 1; pad_in[1] = 1; pad_in[2] = 1; lead; settle;
            chk(pad_out(2) === 1'b1, "seq: capture 1 (1^1^1)");
            launch; pad_in[4] = 0; pad_in[0] = 0; pad_in[1] = 0; pad_in[2] = 0; lead; settle;
            chk(pad_out(2) === 1'b1, "seq: hold 1 with en=0, data 0");
            launch; pad_in[5] = 1; lead; settle;
            chk(pad_out(2) === 1'b0, "seq: reset with en=0");
            launch; pad_in[5] = 0; pad_in[4] = 1; pad_in[0] = 1; lead; settle;
            chk(pad_out(2) === 1'b1, "seq: capture after reset");
            launch; pad_in[4] = 1; pad_in[5] = 1; pad_in[0] = 1; lead; settle;
            chk(pad_out(2) === 1'b0, "seq: reset beats enable and data");
            // random sequence, each vector settled, against a reference register
            refq = 1'b0;
            launch; pad_in[5] = 1; pad_in[4] = 0; lead; settle;
            for (i = 0; i < 100; i = i + 1) begin
                {rst, en, c, b, a} = $random;
                rst = (($random & 7) == 0);
                launch;
                pad_in[0] = a; pad_in[1] = b; pad_in[2] = c; pad_in[4] = en; pad_in[5] = rst;
                lead;
                chk(pad_out(2) === refq, "random: q before the clocks");
                settle;
                if (rst) refq = 1'b0; else if (en) refq = a ^ b ^ c;
                chk(pad_out(2) === refq, "random: q after the clocks");
            end
        end
    endtask

    // ------------------------------- oracles 3-6: routability corpus (issue #115)
    // The stamped oracles, exhaustive over every input vector, each vector
    // settled BEL_CYCLES*depth clocks. pad slots: a b c d en rst e f = 0..7;
    // outputs y w q v z = 0..4
    task run_corpus_comb;
        integer v;
        reg a, b, c, d, e, f, t;
        reg [3:0] prev, got, mask;
        begin
            // the outputs the design uses, {z, v, w, y}; the others are unwired
            case (design_name)
                "quad4":    mask = 4'b1111;
                "fan4":     mask = 4'b1111;
                "casc2":    mask = 4'b0001;
                "casc_fan": mask = 4'b1011;
                default:    mask = 4'b0000;
            endcase
            prev = 4'b0;
            for (v = 0; v < 64; v = v + 1) begin
                {f, e, d, c, b, a} = v[5:0];
                launch;
                pad_in[0] = a; pad_in[1] = b; pad_in[2] = c; pad_in[3] = d; pad_in[6] = e; pad_in[7] = f;
                lead;
                repeat (BEL_CYCLES-1) begin
                    pulse;
                    if (v > 0) begin
                        got = {pad_out(4), pad_out(3), pad_out(1), pad_out(0)} & mask;
                        chk(got === prev, "outputs still previous before BEL capture");
                    end
                end
                settle_rest;
                t = a ^ b ^ c ^ d;
                case (design_name)
                    "quad4": begin
                        chk(pad_out(0) === (a ^ b ^ c ^ d),       "y = a^b^c^d");
                        chk(pad_out(1) === ((a & b) | (c & d)),   "w = ab|cd");
                        chk(pad_out(4) === ((a | b) & (c | d)),   "z = (a|b)&(c|d)");
                        chk(pad_out(3) === (a ? (b ^ c) : d),     "v = a ? b^c : d");
                        prev = {((a | b) & (c | d)), (a ? (b ^ c) : d), ((a & b) | (c & d)), (a ^ b ^ c ^ d)};
                    end
                    "fan4": begin
                        chk(pad_out(0) === (a ^ b),               "y = a^b");
                        chk(pad_out(1) === (a & c),               "w = a&c");
                        chk(pad_out(4) === (a | d),               "z = a|d");
                        chk(pad_out(3) === (a ^ (c & d)),         "v = a^(c&d)");
                        prev = {(a | d), (a ^ (c & d)), (a & c), (a ^ b)};
                    end
                    "casc2": begin
                        chk(pad_out(0) === ((t & e) ^ f),        "y = ((a^b^c^d)&e)^f");
                        prev = {3'b0, ((t & e) ^ f)};
                    end
                    "casc_fan": begin
                        chk(pad_out(0) === (t & e),               "y = t&e");
                        chk(pad_out(1) === (t | e),               "w = t|e");
                        chk(pad_out(4) === (t ^ e),               "z = t^e");
                        prev = {(t ^ e), 1'b0, (t | e), (t & e)};
                    end
                    default: chk(1'b0, "unknown corpus design");
                endcase
            end
        end
    endtask

    //   @(posedge clk)  q <= rst ? 0 : (en ? ((a^b^c^d)&e) : q)
    // (regcasc: two combinational BELs before the registered one, depth 3.)
    task run_regcasc;
        integer s, v, i;
        reg a, b, c, d, e, en, rst, expect_q, refq;
        begin
            for (s = 0; s < 2; s = s + 1)
                for (v = 0; v < 128; v = v + 1) begin
                    // establish state s through the programmed fabric
                    launch;
                    pad_in[3] = 0; pad_in[6] = 1;
                    if (s == 0) begin
                        pad_in[0] = 1; pad_in[1] = 0; pad_in[2] = 0; pad_in[4] = 0; pad_in[5] = 1;
                    end else begin
                        pad_in[0] = 1; pad_in[1] = 0; pad_in[2] = 0; pad_in[4] = 1; pad_in[5] = 0;
                    end
                    lead; settle;
                    chk(pad_out(2) === s[0], "established state");
                    {rst, en, e, d, c, b, a} = v[6:0];
                    launch;
                    pad_in[0] = a; pad_in[1] = b; pad_in[2] = c; pad_in[3] = d; pad_in[6] = e;
                    pad_in[4] = en; pad_in[5] = rst;
                    lead;
                    chk(pad_out(2) === s[0], "q holds until the clock edge");
                    repeat (BEL_CYCLES-1) begin
                        pulse;
                        chk(pad_out(2) === s[0], "q holds before BEL capture");
                    end
                    settle_rest;
                    expect_q = rst ? 1'b0 : en ? ((a ^ b ^ c ^ d) & e) : s[0];
                    chk(pad_out(2) === expect_q, "q after the pipeline fills");
                end
            refq = 1'b0;
            launch; pad_in[5] = 1; pad_in[4] = 0; lead; settle;
            for (i = 0; i < 60; i = i + 1) begin
                {rst, en, e, d, c, b, a} = $random;
                rst = (($random & 7) == 0);
                launch;
                pad_in[0] = a; pad_in[1] = b; pad_in[2] = c; pad_in[3] = d; pad_in[6] = e;
                pad_in[4] = en; pad_in[5] = rst;
                lead;
                chk(pad_out(2) === refq, "random: q before the clocks");
                settle;
                if (rst) refq = 1'b0; else if (en) refq = (a ^ b ^ c ^ d) & e;
                chk(pad_out(2) === refq, "random: q after the clocks");
            end
        end
    endtask

    // issue #156: one registered LUT4 BEL (any of A..D) with real EN/SR nets:
    //   @(posedge clk)  q <= rst ? 0 : (en ? ((a & b) ^ (c | d)) : q)
    // The exhaustive and directed parts are the stamped oracle with every
    // vector settled. The random part is the back-to-back check (header,
    // item 4): one vector per clock against a cycle-accurate model of the
    // tile. The output register sees the enable, reset and LUT inputs that
    // were sampled BEL_CYCLES-1 rising edges before the current edge.
    task run_regbel;
        integer s, v, i;
        reg a, b, c, d, en, rst, expect_q, refq;
        reg [BEL_CYCLES-2:0] m_rst, m_en, m_f;
        begin
            for (s = 0; s < 2; s = s + 1)
                for (v = 0; v < 64; v = v + 1) begin
                    launch;
                    if (s == 0) begin
                        pad_in[0] = 1; pad_in[1] = 1; pad_in[2] = 0; pad_in[3] = 0; pad_in[4] = 0; pad_in[5] = 1;
                    end else begin
                        pad_in[0] = 1; pad_in[1] = 1; pad_in[2] = 0; pad_in[3] = 0; pad_in[4] = 1; pad_in[5] = 0;
                    end
                    lead; settle;
                    chk(pad_out(2) === s[0], "established state");
                    {rst, en, d, c, b, a} = v[5:0];
                    launch;
                    pad_in[0] = a; pad_in[1] = b; pad_in[2] = c; pad_in[3] = d;
                    pad_in[4] = en; pad_in[5] = rst;
                    lead;
                    chk(pad_out(2) === s[0], "q holds until the clock edge");
                    repeat (BEL_CYCLES-1) begin
                        pulse;
                        chk(pad_out(2) === s[0], "q holds before BEL capture");
                    end
                    settle_rest;
                    expect_q = rst ? 1'b0 : en ? ((a & b) ^ (c | d)) : s[0];
                    chk(pad_out(2) === expect_q, "q after the pipeline fills");
                end
            // directed: reset, capture 1, hold 1 (en=0, data 0), reset with en=0,
            // capture after reset, reset beats enable and data
            launch; pad_in[5] = 1; pad_in[4] = 0; lead; settle;
            chk(pad_out(2) === 1'b0, "seq: reset");
            launch; pad_in[5] = 0; pad_in[4] = 1; pad_in[0] = 1; pad_in[1] = 1; pad_in[2] = 0; pad_in[3] = 0; lead; settle;
            chk(pad_out(2) === 1'b1, "seq: capture 1");
            launch; pad_in[4] = 0; pad_in[0] = 0; pad_in[1] = 0; lead; settle;
            chk(pad_out(2) === 1'b1, "seq: hold 1 with en=0, data 0");
            launch; pad_in[5] = 1; lead; settle;
            chk(pad_out(2) === 1'b0, "seq: reset with en=0");
            launch; pad_in[5] = 0; pad_in[4] = 1; pad_in[2] = 1; lead; settle;
            chk(pad_out(2) === 1'b1, "seq: capture after reset");
            launch; pad_in[4] = 1; pad_in[5] = 1; pad_in[0] = 1; pad_in[1] = 1; pad_in[2] = 0; pad_in[3] = 0; lead; settle;
            chk(pad_out(2) === 1'b0, "seq: reset beats enable and data");
            // back to back: one vector per clock; EN, SR and data change
            // between consecutive cycles
            refq = 1'b0; m_rst = '1; m_en = '0; m_f = '0;
            launch; pad_in[5] = 1; pad_in[4] = 0; lead; settle;
            for (i = 0; i < 300; i = i + 1) begin
                {rst, en, d, c, b, a} = $random;
                rst = (($random & 7) == 0);
                launch;
                pad_in[0] = a; pad_in[1] = b; pad_in[2] = c; pad_in[3] = d;
                pad_in[4] = en; pad_in[5] = rst;
                lead;
                // timed: the launch edge above captured vector i-1
                if (timed && i > 0) chk(pad_out(2) === refq, "back-to-back: q after edge");
                chk(pad_out(2) === refq, "back-to-back: q before edge");
                if (!timed) pulse;
                if (m_rst[BEL_CYCLES-2]) refq = 1'b0;
                else if (m_en[BEL_CYCLES-2]) refq = m_f[BEL_CYCLES-2];
                m_rst = {m_rst, rst}; m_en = {m_en, en}; m_f = {m_f, (a & b) ^ (c | d)};
                if (!timed) chk(pad_out(2) === refq, "back-to-back: q after edge");
            end
            if (timed) begin
                pulse;                  // captures the last vector
                chk(pad_out(2) === refq, "back-to-back: q after edge");
            end
        end
    endtask

    task run_design;
        begin
            if (is_comb) run_comb;
            else if (design_name == "reg") run_reg;
            else if (design_name == "regcasc") run_regcasc;
            else if (design_name == "regbel") run_regbel;
            else run_corpus_comb;
        end
    endtask

    // the environment variants a correct programming must be immune to
    task run_all_env(input integer nrand);
        integer i;
        begin
            launch; unused = 16'h0000; run_design;
            launch; unused = 16'hFFFF; run_design;
            launch; unused = 16'hAAAA; run_design;
            launch; unused = 16'h5555; run_design;
            for (i = 0; i < nrand; i = i + 1) begin launch; unused = $random; run_design; end
        end
    endtask

    // ------------------------------------------------------------------ main
    integer i, m, det, surv, nmut, nper;
    reg [157:0] saved_cfg, stamped_cfg;
    reg need_ok;

    initial begin
        pad_in = 8'b0; unused = 16'b0;
        tin = 16'b0;
        is_comb = 1'b1; do_mutate = 1'b0; expect_reject = 1'b0;
        if (!$value$plusargs("bin=%s", f_bin) || !$value$plusargs("map=%s", f_map) ||
            !$value$plusargs("wiring=%s", f_wire) || !$value$plusargs("design=%s", design_name)) begin
            $display("FAIL: %m: need +bin= +map= +wiring= +design=");
            $finish;
        end
        is_comb = (design_name == "comb");
        do_mutate = $test$plusargs("mutate");
        expect_reject = $test$plusargs("expect_reject");
        verbose = $test$plusargs("verbose");
        if ($value$plusargs("clk_half_ns=%f", clk_half)) ;
        if ($value$plusargs("sample_ns=%f", sample_lead)) ;
        timed = $value$plusargs("launch_ns=%f", launch_dly);
        // the inputs set at time 0 get a full cycle, as if launched by an edge
        launched = timed;
        if (clk_half <= 0.0 || (timed ? launch_dly <= 0.0 || launch_dly >= clk_half ||
                                        sample_lead <= 0.0 || sample_lead >= clk_half
                                      : sample_lead != 0.0)) begin
            $display("FAIL: %m: bad +clk_half_ns= / +launch_ns= / +sample_ns="); $finish;
        end

        read_map;
        read_manifest;
        // the oracle needs these ports to be wired by the mapping
        case (design_name)
            "comb":     need_ok = &slot_wired_in[3:0] && slot_wired_out[0] && slot_wired_out[1];
            "reg":      need_ok = &slot_wired_in[2:0] && slot_wired_in[4] && slot_wired_in[5] && slot_wired_out[2];
            "quad4",
            "fan4":     need_ok = &slot_wired_in[3:0] && slot_wired_out[0] && slot_wired_out[1] &&
                                  slot_wired_out[3] && slot_wired_out[4];
            "casc2":    need_ok = &slot_wired_in[3:0] && slot_wired_in[6] && slot_wired_in[7] && slot_wired_out[0];
            "casc_fan": need_ok = &slot_wired_in[3:0] && slot_wired_in[6] && slot_wired_out[0] &&
                                  slot_wired_out[1] && slot_wired_out[4];
            "regcasc":  need_ok = &slot_wired_in[3:0] && slot_wired_in[4] && slot_wired_in[5] &&
                                  slot_wired_in[6] && slot_wired_out[2];
            "regbel":   need_ok = &slot_wired_in[5:0] && slot_wired_out[2];
            default:    need_ok = 1'b0;
        endcase
        if (!need_ok) begin $display("FAIL: %m[%0s]: manifest lacks required ports", design_name); $finish; end
        // BELs on the longest pad-to-pad path: one per BEL the design cascades
        case (design_name)
            "comb", "quad4", "fan4", "regbel": depth = 1;
            "casc2", "casc_fan", "reg":         depth = 2;
            "regcasc":                          depth = 3;
            default:                            depth = 1;
        endcase

        load_bitstream;
        if (expect_reject) begin
            if (load_ok) $display("FAIL: %m[%0s]: malformed stream was ACCEPTED", design_name);
            else $display("PASS: %m[%0s] loader rejected the malformed stream (%0s)", design_name, reject_reason);
            $finish;
        end
        if (!load_ok) begin
            $display("FAIL: %m[%0s]: loader rejected a stream that must load: %0s", design_name, reject_reason);
            $finish;
        end
        stamped_cfg = cfg;
        $display("CFG=%040h", {2'b00, cfg});
        tie_controls;
        $display("CFG_TIED=%040h", {2'b00, cfg});
        $display("%0d-stage tile: depth %0d (%0d clocks pad to pad); %0d CAP loopbacks, %0d BELs used, %0d EN ties high, %0d SR tie low, %0d select fields patched",
                 BEL_CYCLES, depth, BEL_CYCLES*depth, n_loops, nbel, ntie_hi, ntie_lo, npatch);

        // (1) the programmed tile implements the mapped design
        cur_fail = 0;
        run_all_env(4);
        fails = fails + cur_fail;
        chk(1'b1, "end of baseline");
        $display("baseline: %0d checks, %0d failures", checks, cur_fail);

        // (2) deliberate perturbation of the loaded configuration must be detected
        det = 0; surv = 0; nmut = 0; ndrop = 0;
        if (do_mutate) begin
            saved_cfg = cfg; clean_cfg = cfg;
            for (m = 0; m < nsel; m = m + 1) begin     // every used routing-select bit
                flush_loops;
                launch;
                cfg = saved_cfg ^ (158'b1 << sel_list[m]);
                apply_cfg;
                cur_fail = 0; run_all_env(2); nmut = nmut + 1;
                if (cur_fail > 0) det = det + 1;
                else begin surv = surv + 1; $display("  SURVIVED: flip of routing-select cfg[%0d]", sel_list[m]); end
            end
            for (m = 0; m < nbel; m = m + 1) begin
                // comb/reg (#74): LUT bits 0 and 1 of every used BEL.
                // corpus designs (#115): the whole LUT table inverted. A single
                // LUT entry can be legitimately unobservable (e.g. an entry only read while
                // EN=0 on a flop BEL) and which entry that is depends on the placement.
                // The stamped bench flips reg_sel here as well; on this tile that bit
                // has no effect, so its flip is dropped and named (header, item 5).
                nper = (is_comb || design_name == "reg") ? 2 : 1;
                ndrop = ndrop + 1;
                $display("DROPPED: flip of BEL %0d reg_sel cfg[%0d] -- no effect on the pipelined tile (output register mandatory)",
                         bel_list[m], 17*bel_list[m] + 16);
                for (i = 0; i < nper; i = i + 1) begin
                    flush_loops;
                    launch;
                    if (nper == 2)
                        cfg = saved_cfg ^ (158'b1 << (17*bel_list[m] + i));
                    else
                        cfg = saved_cfg ^ (158'hFFFF << (17*bel_list[m]));
                    apply_cfg;
                    cur_fail = 0; run_all_env(2); nmut = nmut + 1;
                    if (cur_fail > 0) det = det + 1;
                    else begin surv = surv + 1; $display("  SURVIVED: flip of BEL %0d cfg bit %0d", bel_list[m], i); end
                end
            end
            flush_loops;
            fails = fails + surv;
            // restored configuration still passes
            cur_fail = 0; run_all_env(1); fails = fails + cur_fail;
        end

        report_timing;
        if (fails == 0)
            $display("PASS: %m[%0s] (%0d checks, 0 failures; %0d/%0d perturbations detected, %0d reg_sel flips dropped by name)",
                     design_name, checks, det, nmut, ndrop);
        else
            $display("FAIL: %m[%0s] (%0d checks, %0d failures, %0d perturbations survived)",
                     design_name, checks, fails, surv);
        $finish;
    end

endmodule
