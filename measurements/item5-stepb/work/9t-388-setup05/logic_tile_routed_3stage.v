module logic_tile_routed_3stage (clk,
    cfg,
    e_in,
    e_out,
    n_in,
    n_out,
    s_in,
    s_out,
    w_in,
    w_out);
 input clk;
 input [157:0] cfg;
 input [3:0] e_in;
 output [3:0] e_out;
 input [3:0] n_in;
 output [3:0] n_out;
 input [3:0] s_in;
 output [3:0] s_out;
 input [3:0] w_in;
 output [3:0] w_out;

 wire \g_slice[0].ce_q ;
 wire \g_slice[0].rst_q ;
 wire \g_slice[1].ce_q ;
 wire \g_slice[1].rst_q ;
 wire \g_slice[2].ce_q ;
 wire \g_slice[2].rst_q ;
 wire \g_slice[3].ce_q ;
 wire \g_slice[3].rst_q ;
 wire \g_slice[0].u_output/_0_ ;
 wire \g_slice[0].u_output/_1_ ;
 wire \g_slice[0].u_output/_2_ ;
 wire \g_slice[0].u_output/_3_ ;
 wire \g_slice[1].u_output/_0_ ;
 wire \g_slice[1].u_output/_1_ ;
 wire \g_slice[1].u_output/_2_ ;
 wire \g_slice[1].u_output/_3_ ;
 wire \g_slice[2].u_output/_0_ ;
 wire \g_slice[2].u_output/_1_ ;
 wire \g_slice[2].u_output/_2_ ;
 wire \g_slice[2].u_output/_3_ ;
 wire \g_slice[3].u_output/_0_ ;
 wire \g_slice[3].u_output/_1_ ;
 wire \g_slice[3].u_output/_2_ ;
 wire \g_slice[3].u_output/_3_ ;
 wire \u_sm/_000_ ;
 wire clknet_3_2__leaf_clk;
 wire \u_sm/_002_ ;
 wire \u_sm/net3 ;
 wire \u_sm/_004_ ;
 wire \u_sm/_005_ ;
 wire \u_sm/_006_ ;
 wire clknet_0_clk;
 wire clknet_3_1__leaf_clk;
 wire \u_sm/_009_ ;
 wire \u_sm/_010_ ;
 wire \u_sm/_011_ ;
 wire \u_sm/_012_ ;
 wire \u_sm/_013_ ;
 wire \u_sm/_014_ ;
 wire \u_sm/_015_ ;
 wire \u_sm/_016_ ;
 wire \u_sm/_017_ ;
 wire \u_sm/_018_ ;
 wire \u_sm/_019_ ;
 wire \u_sm/_020_ ;
 wire \u_sm/_021_ ;
 wire \u_sm/_022_ ;
 wire \u_sm/_023_ ;
 wire \u_sm/_024_ ;
 wire \u_sm/_025_ ;
 wire \u_sm/_026_ ;
 wire \u_sm/_027_ ;
 wire \u_sm/_028_ ;
 wire \u_sm/_029_ ;
 wire \u_sm/_030_ ;
 wire \u_sm/_031_ ;
 wire \u_sm/_032_ ;
 wire \u_sm/_033_ ;
 wire \u_sm/_034_ ;
 wire \u_sm/_035_ ;
 wire \u_sm/_036_ ;
 wire \u_sm/_037_ ;
 wire \u_sm/_038_ ;
 wire \u_sm/_039_ ;
 wire \u_sm/_040_ ;
 wire \u_sm/_041_ ;
 wire \u_sm/_042_ ;
 wire \u_sm/_043_ ;
 wire \u_sm/_044_ ;
 wire \u_sm/_045_ ;
 wire \u_sm/_046_ ;
 wire \u_sm/_047_ ;
 wire \u_sm/_048_ ;
 wire \u_sm/_049_ ;
 wire \u_sm/_050_ ;
 wire \u_sm/_051_ ;
 wire \u_sm/_052_ ;
 wire \u_sm/_053_ ;
 wire \u_sm/_054_ ;
 wire \u_sm/_055_ ;
 wire \u_sm/_056_ ;
 wire \u_sm/_057_ ;
 wire \u_sm/_058_ ;
 wire \u_sm/_059_ ;
 wire \u_sm/_060_ ;
 wire \u_sm/_061_ ;
 wire \u_sm/_062_ ;
 wire \u_sm/_063_ ;
 wire \u_sm/_064_ ;
 wire \u_sm/_065_ ;
 wire \u_sm/_066_ ;
 wire \u_sm/_067_ ;
 wire \u_sm/_068_ ;
 wire \u_sm/_069_ ;
 wire \u_sm/_070_ ;
 wire \u_sm/_071_ ;
 wire \u_sm/_072_ ;
 wire \u_sm/_073_ ;
 wire \u_sm/_074_ ;
 wire \u_sm/_075_ ;
 wire \u_sm/_076_ ;
 wire \u_sm/_077_ ;
 wire \u_sm/_078_ ;
 wire \u_sm/_079_ ;
 wire \u_sm/_080_ ;
 wire \u_sm/_081_ ;
 wire \u_sm/_082_ ;
 wire \u_sm/_083_ ;
 wire \u_sm/_084_ ;
 wire \u_sm/_085_ ;
 wire \u_sm/_086_ ;
 wire \u_sm/_087_ ;
 wire \u_sm/_088_ ;
 wire \u_sm/_089_ ;
 wire \u_sm/_090_ ;
 wire \u_sm/_091_ ;
 wire \u_sm/_092_ ;
 wire \u_sm/_093_ ;
 wire \u_sm/_094_ ;
 wire \u_sm/_095_ ;
 wire \u_sm/_096_ ;
 wire \u_sm/_097_ ;
 wire \u_sm/_098_ ;
 wire \u_sm/_099_ ;
 wire \u_sm/_100_ ;
 wire \u_sm/_101_ ;
 wire \u_sm/_102_ ;
 wire \u_sm/_103_ ;
 wire \u_sm/_104_ ;
 wire \u_sm/_105_ ;
 wire \u_sm/_106_ ;
 wire \u_sm/_107_ ;
 wire \u_sm/_108_ ;
 wire \u_sm/_109_ ;
 wire \u_sm/_110_ ;
 wire \u_sm/_111_ ;
 wire \u_sm/_112_ ;
 wire \u_sm/_113_ ;
 wire \u_sm/_114_ ;
 wire \u_sm/_115_ ;
 wire clknet_3_0__leaf_clk;
 wire clknet_3_3__leaf_clk;
 wire clknet_3_4__leaf_clk;
 wire clknet_3_5__leaf_clk;
 wire clknet_3_6__leaf_clk;
 wire clknet_3_7__leaf_clk;
 wire net;
 wire \u_sm/net4 ;
 wire \u_sm/net5 ;
 wire \g_slice[2].u_output/net9 ;
 wire \u_sm/net11 ;
 wire net12;
 wire \u_sm/net13 ;
 wire net14;
 wire \u_sm/net15 ;
 wire net16;
 wire \u_sm/net17 ;
 wire net18;
 wire \u_sm/net19 ;
 wire net20;
 wire \u_sm/net21 ;
 wire net22;
 wire \u_sm/net23 ;
 wire net24;
 wire \u_sm/net25 ;
 wire net26;
 wire \u_sm/net27 ;
 wire net28;
 wire \u_sm/net29 ;
 wire net30;
 wire \u_sm/net31 ;
 wire net32;
 wire \u_sm/net33 ;
 wire net34;
 wire \u_sm/net35 ;
 wire net36;
 wire \u_sm/net37 ;
 wire net38;
 wire \u_sm/net39 ;
 wire net40;
 wire \u_sm/net41 ;
 wire net42;
 wire \u_sm/net43 ;
 wire net44;
 wire \u_sm/net45 ;
 wire net46;
 wire \u_sm/net47 ;
 wire net48;
 wire \u_sm/net49 ;
 wire net50;
 wire \g_slice[0].u_mid/net51 ;
 wire \g_slice[0].u_mid/net52 ;
 wire \g_slice[1].u_mid/net53 ;
 wire \g_slice[1].u_mid/net54 ;
 wire \g_slice[0].u_mid/net55 ;
 wire \g_slice[0].u_mid/net56 ;
 wire \g_slice[1].u_mid/net57 ;
 wire \g_slice[1].u_mid/net58 ;
 wire \g_slice[1].u_mid/net59 ;
 wire \g_slice[1].u_mid/net60 ;
 wire \g_slice[3].u_mid/net61 ;
 wire \g_slice[3].u_mid/net62 ;
 wire \g_slice[2].u_mid/net63 ;
 wire \g_slice[0].u_mid/net64 ;
 wire \g_slice[0].u_mid/net65 ;
 wire \g_slice[2].u_mid/net66 ;
 wire \g_slice[2].u_mid/net67 ;
 wire \g_slice[3].u_mid/net68 ;
 wire \g_slice[3].u_mid/net69 ;
 wire \g_slice[3].u_mid/net70 ;
 wire \g_slice[3].u_mid/net71 ;
 wire \g_slice[1].u_mid/net72 ;
 wire \g_slice[1].u_mid/net73 ;
 wire \g_slice[0].u_mid/net74 ;
 wire \g_slice[0].u_mid/net75 ;
 wire \g_slice[3].u_mid/net76 ;
 wire \g_slice[2].u_mid/net77 ;
 wire \u_sm/net78 ;
 wire \g_slice[2].u_mid/net79 ;
 wire \g_slice[2].u_mid/net80 ;
 wire \g_slice[2].u_mid/net81 ;
 wire \g_slice[3].u_mid/net82 ;
 wire \g_slice[2].u_mid/net83 ;
 wire \u_sm/net84 ;
 wire \u_sm/net85 ;
 wire \u_sm/net86 ;
 wire \g_slice[2].u_mid/net87 ;
 wire \g_slice[2].u_mid/net88 ;
 wire \g_slice[2].u_mid/net89 ;
 wire \g_slice[3].u_mid/net90 ;
 wire \g_slice[2].u_mid/net91 ;
 wire \g_slice[2].u_mid/net92 ;
 wire \g_slice[2].u_mid/net93 ;
 wire \g_slice[2].u_mid/net94 ;
 wire \g_slice[3].u_mid/net95 ;
 wire \g_slice[2].u_mid/net96 ;
 wire [3:0] bel_en;
 wire [3:0] bel_en_q;
 wire [3:0] bel_o;
 wire [0:0] bel_sr;
 wire [3:0] bel_sr_q;
 wire [3:0] \g_slice[0].partial_q ;
 wire [1:0] \g_slice[0].select_q ;
 wire [0:0] \g_slice[0].u_mid/_00_ ;
 wire [0:0] \g_slice[0].u_mid/_01_ ;
 wire [0:0] \g_slice[0].u_mid/_02_ ;
 wire [0:0] \g_slice[0].u_mid/_03_ ;
 wire [3:0] \g_slice[1].partial_q ;
 wire [1:0] \g_slice[1].select_q ;
 wire [0:0] \g_slice[1].u_mid/_00_ ;
 wire [0:0] \g_slice[1].u_mid/_01_ ;
 wire [0:0] \g_slice[1].u_mid/_02_ ;
 wire [0:0] \g_slice[1].u_mid/_03_ ;
 wire [3:0] \g_slice[2].partial_q ;
 wire [1:0] \g_slice[2].select_q ;
 wire [0:0] \g_slice[2].u_mid/_00_ ;
 wire [0:0] \g_slice[2].u_mid/_01_ ;
 wire [0:0] \g_slice[2].u_mid/_02_ ;
 wire [0:0] \g_slice[2].u_mid/_03_ ;
 wire [3:0] \g_slice[3].partial_q ;
 wire [1:0] \g_slice[3].select_q ;
 wire [0:0] \g_slice[3].u_mid/_00_ ;
 wire [0:0] \g_slice[3].u_mid/_01_ ;
 wire [0:0] \g_slice[3].u_mid/_02_ ;
 wire [0:0] \g_slice[3].u_mid/_03_ ;
 wire [15:0] lut_in;
 wire [15:0] lut_in_q;

 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _00_ (.D(net40),
    .CLK(clknet_3_7__leaf_clk),
    .Q(lut_in_q[0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _01_ (.D(net44),
    .CLK(clknet_3_7__leaf_clk),
    .Q(lut_in_q[1]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _02_ (.D(net46),
    .CLK(clknet_3_7__leaf_clk),
    .Q(lut_in_q[2]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _03_ (.D(net38),
    .CLK(clknet_3_5__leaf_clk),
    .Q(lut_in_q[3]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _04_ (.D(net32),
    .CLK(clknet_3_5__leaf_clk),
    .Q(lut_in_q[4]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _05_ (.D(net26),
    .CLK(clknet_3_4__leaf_clk),
    .Q(lut_in_q[5]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _06_ (.D(net22),
    .CLK(clknet_3_0__leaf_clk),
    .Q(lut_in_q[6]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _07_ (.D(net20),
    .CLK(clknet_3_4__leaf_clk),
    .Q(lut_in_q[7]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _08_ (.D(net28),
    .CLK(clknet_3_3__leaf_clk),
    .Q(lut_in_q[8]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _09_ (.D(net18),
    .CLK(clknet_3_3__leaf_clk),
    .Q(lut_in_q[9]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _10_ (.D(net14),
    .CLK(clknet_3_3__leaf_clk),
    .Q(lut_in_q[10]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _11_ (.D(net34),
    .CLK(clknet_3_2__leaf_clk),
    .Q(lut_in_q[11]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _12_ (.D(net42),
    .CLK(clknet_3_0__leaf_clk),
    .Q(lut_in_q[12]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _13_ (.D(net30),
    .CLK(clknet_3_1__leaf_clk),
    .Q(lut_in_q[13]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _14_ (.D(net16),
    .CLK(clknet_3_1__leaf_clk),
    .Q(lut_in_q[14]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _15_ (.D(net50),
    .CLK(clknet_3_0__leaf_clk),
    .Q(lut_in_q[15]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _16_ (.D(net48),
    .CLK(clknet_3_6__leaf_clk),
    .Q(bel_en_q[0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _17_ (.D(net24),
    .CLK(clknet_3_3__leaf_clk),
    .Q(bel_en_q[1]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _18_ (.D(net12),
    .CLK(clknet_3_1__leaf_clk),
    .Q(bel_en_q[2]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _19_ (.D(net36),
    .CLK(clknet_3_1__leaf_clk),
    .Q(bel_en_q[3]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _20_ (.D(bel_sr[0]),
    .CLK(clknet_3_6__leaf_clk),
    .Q(bel_sr_q[0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _21_ (.D(bel_sr[0]),
    .CLK(clknet_3_4__leaf_clk),
    .Q(bel_sr_q[1]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _22_ (.D(bel_sr[0]),
    .CLK(clknet_3_2__leaf_clk),
    .Q(bel_sr_q[2]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 _23_ (.D(bel_sr[0]),
    .CLK(clknet_3_1__leaf_clk),
    .Q(bel_sr_q[3]));
 gf180mcu_fd_sc_mcu9t5v0__buf_4 clkbuf_0_clk (.I(clk),
    .Z(clknet_0_clk));
 gf180mcu_fd_sc_mcu9t5v0__buf_4 clkbuf_3_0__f_clk (.I(clknet_0_clk),
    .Z(clknet_3_0__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__buf_4 clkbuf_3_1__f_clk (.I(clknet_0_clk),
    .Z(clknet_3_1__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__buf_4 clkbuf_3_2__f_clk (.I(clknet_0_clk),
    .Z(clknet_3_2__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__buf_4 clkbuf_3_3__f_clk (.I(clknet_0_clk),
    .Z(clknet_3_3__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__buf_4 clkbuf_3_4__f_clk (.I(clknet_0_clk),
    .Z(clknet_3_4__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__buf_4 clkbuf_3_5__f_clk (.I(clknet_0_clk),
    .Z(clknet_3_5__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__buf_4 clkbuf_3_6__f_clk (.I(clknet_0_clk),
    .Z(clknet_3_6__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__buf_4 clkbuf_3_7__f_clk (.I(clknet_0_clk),
    .Z(clknet_3_7__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__inv_3 clkload0 (.I(clknet_3_0__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__inv_4 clkload1 (.I(clknet_3_2__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__inv_4 clkload2 (.I(clknet_3_3__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__inv_4 clkload3 (.I(clknet_3_4__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__inv_4 clkload4 (.I(clknet_3_5__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__inv_4 clkload5 (.I(clknet_3_6__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_3 clkload6 (.I(clknet_3_7__leaf_clk));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[0].u_mid/_04_  (.I0(cfg[0]),
    .I1(cfg[1]),
    .I2(cfg[2]),
    .I3(\g_slice[0].u_mid/net64 ),
    .S0(lut_in_q[0]),
    .S1(lut_in_q[1]),
    .Z(\g_slice[0].u_mid/_00_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[0].u_mid/_05_  (.I0(cfg[8]),
    .I1(cfg[9]),
    .I2(cfg[10]),
    .I3(\g_slice[0].u_mid/net55 ),
    .S0(lut_in_q[0]),
    .S1(lut_in_q[1]),
    .Z(\g_slice[0].u_mid/_02_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[0].u_mid/_06_  (.I0(cfg[4]),
    .I1(cfg[5]),
    .I2(cfg[6]),
    .I3(\g_slice[0].u_mid/net51 ),
    .S0(lut_in_q[0]),
    .S1(lut_in_q[1]),
    .Z(\g_slice[0].u_mid/_01_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[0].u_mid/_07_  (.I0(cfg[12]),
    .I1(cfg[13]),
    .I2(cfg[14]),
    .I3(\g_slice[0].u_mid/net74 ),
    .S0(lut_in_q[0]),
    .S1(lut_in_q[1]),
    .Z(\g_slice[0].u_mid/_03_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[0].u_mid/_08_  (.D(\g_slice[0].u_mid/net75 ),
    .CLK(clknet_3_6__leaf_clk),
    .Q(\g_slice[0].partial_q [3]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[0].u_mid/_09_  (.D(\g_slice[0].u_mid/net56 ),
    .CLK(clknet_3_5__leaf_clk),
    .Q(\g_slice[0].partial_q [2]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[0].u_mid/_10_  (.D(\g_slice[0].u_mid/net52 ),
    .CLK(clknet_3_7__leaf_clk),
    .Q(\g_slice[0].partial_q [1]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[0].u_mid/_11_  (.D(\g_slice[0].u_mid/net65 ),
    .CLK(clknet_3_7__leaf_clk),
    .Q(\g_slice[0].partial_q [0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[0].u_mid/_12_  (.D(lut_in_q[2]),
    .CLK(clknet_3_7__leaf_clk),
    .Q(\g_slice[0].select_q [0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[0].u_mid/_13_  (.D(lut_in_q[3]),
    .CLK(clknet_3_7__leaf_clk),
    .Q(\g_slice[0].select_q [1]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[0].u_mid/_14_  (.D(bel_en_q[0]),
    .CLK(clknet_3_7__leaf_clk),
    .Q(\g_slice[0].ce_q ));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[0].u_mid/_15_  (.D(bel_sr_q[0]),
    .CLK(clknet_3_6__leaf_clk),
    .Q(\g_slice[0].rst_q ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[0].u_mid/hold51  (.I(cfg[7]),
    .Z(\g_slice[0].u_mid/net51 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[0].u_mid/hold52  (.I(\g_slice[0].u_mid/_01_ [0]),
    .Z(\g_slice[0].u_mid/net52 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[0].u_mid/hold55  (.I(cfg[11]),
    .Z(\g_slice[0].u_mid/net55 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[0].u_mid/hold56  (.I(\g_slice[0].u_mid/_02_ [0]),
    .Z(\g_slice[0].u_mid/net56 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[0].u_mid/hold64  (.I(cfg[3]),
    .Z(\g_slice[0].u_mid/net64 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[0].u_mid/hold65  (.I(\g_slice[0].u_mid/_00_ [0]),
    .Z(\g_slice[0].u_mid/net65 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[0].u_mid/hold74  (.I(cfg[15]),
    .Z(\g_slice[0].u_mid/net74 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[0].u_mid/hold75  (.I(\g_slice[0].u_mid/_03_ [0]),
    .Z(\g_slice[0].u_mid/net75 ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[0].u_output/_4_  (.I0(\g_slice[0].partial_q [0]),
    .I1(\g_slice[0].partial_q [1]),
    .I2(\g_slice[0].partial_q [2]),
    .I3(\g_slice[0].partial_q [3]),
    .S0(\g_slice[0].select_q [0]),
    .S1(\g_slice[0].select_q [1]),
    .Z(\g_slice[0].u_output/_1_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \g_slice[0].u_output/_5_  (.I(\g_slice[0].u_output/_1_ ),
    .ZN(\g_slice[0].u_output/_2_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_1 \g_slice[0].u_output/_6_  (.A1(bel_o[0]),
    .A2(\g_slice[0].ce_q ),
    .ZN(\g_slice[0].u_output/_3_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi211_1 \g_slice[0].u_output/_7_  (.A1(\g_slice[0].ce_q ),
    .A2(\g_slice[0].u_output/_2_ ),
    .B(\g_slice[0].u_output/_3_ ),
    .C(\g_slice[0].rst_q ),
    .ZN(\g_slice[0].u_output/_0_ ));
 gf180mcu_fd_sc_mcu9t5v0__dffq_2 \g_slice[0].u_output/_8_  (.D(\g_slice[0].u_output/_0_ ),
    .CLK(clknet_3_7__leaf_clk),
    .Q(bel_o[0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[1].u_mid/_04_  (.I0(cfg[17]),
    .I1(cfg[18]),
    .I2(cfg[19]),
    .I3(\g_slice[1].u_mid/net57 ),
    .S0(lut_in_q[4]),
    .S1(lut_in_q[5]),
    .Z(\g_slice[1].u_mid/_00_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[1].u_mid/_05_  (.I0(cfg[25]),
    .I1(cfg[26]),
    .I2(cfg[27]),
    .I3(\g_slice[1].u_mid/net53 ),
    .S0(lut_in_q[4]),
    .S1(lut_in_q[5]),
    .Z(\g_slice[1].u_mid/_02_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[1].u_mid/_06_  (.I0(cfg[21]),
    .I1(cfg[22]),
    .I2(cfg[23]),
    .I3(\g_slice[1].u_mid/net72 ),
    .S0(lut_in_q[4]),
    .S1(lut_in_q[5]),
    .Z(\g_slice[1].u_mid/_01_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[1].u_mid/_07_  (.I0(cfg[29]),
    .I1(cfg[30]),
    .I2(cfg[31]),
    .I3(\g_slice[1].u_mid/net59 ),
    .S0(lut_in_q[4]),
    .S1(lut_in_q[5]),
    .Z(\g_slice[1].u_mid/_03_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[1].u_mid/_08_  (.D(\g_slice[1].u_mid/net60 ),
    .CLK(clknet_3_5__leaf_clk),
    .Q(\g_slice[1].partial_q [3]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[1].u_mid/_09_  (.D(\g_slice[1].u_mid/net54 ),
    .CLK(clknet_3_5__leaf_clk),
    .Q(\g_slice[1].partial_q [2]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[1].u_mid/_10_  (.D(\g_slice[1].u_mid/net73 ),
    .CLK(clknet_3_4__leaf_clk),
    .Q(\g_slice[1].partial_q [1]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[1].u_mid/_11_  (.D(\g_slice[1].u_mid/net58 ),
    .CLK(clknet_3_5__leaf_clk),
    .Q(\g_slice[1].partial_q [0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[1].u_mid/_12_  (.D(lut_in_q[6]),
    .CLK(clknet_3_3__leaf_clk),
    .Q(\g_slice[1].select_q [0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[1].u_mid/_13_  (.D(lut_in_q[7]),
    .CLK(clknet_3_4__leaf_clk),
    .Q(\g_slice[1].select_q [1]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[1].u_mid/_14_  (.D(bel_en_q[1]),
    .CLK(clknet_3_4__leaf_clk),
    .Q(\g_slice[1].ce_q ));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[1].u_mid/_15_  (.D(bel_sr_q[1]),
    .CLK(clknet_3_6__leaf_clk),
    .Q(\g_slice[1].rst_q ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[1].u_mid/hold53  (.I(cfg[28]),
    .Z(\g_slice[1].u_mid/net53 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[1].u_mid/hold54  (.I(\g_slice[1].u_mid/_02_ [0]),
    .Z(\g_slice[1].u_mid/net54 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[1].u_mid/hold57  (.I(cfg[20]),
    .Z(\g_slice[1].u_mid/net57 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[1].u_mid/hold58  (.I(\g_slice[1].u_mid/_00_ [0]),
    .Z(\g_slice[1].u_mid/net58 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[1].u_mid/hold59  (.I(cfg[32]),
    .Z(\g_slice[1].u_mid/net59 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[1].u_mid/hold60  (.I(\g_slice[1].u_mid/_03_ [0]),
    .Z(\g_slice[1].u_mid/net60 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[1].u_mid/hold72  (.I(cfg[24]),
    .Z(\g_slice[1].u_mid/net72 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[1].u_mid/hold73  (.I(\g_slice[1].u_mid/_01_ [0]),
    .Z(\g_slice[1].u_mid/net73 ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[1].u_output/_4_  (.I0(\g_slice[1].partial_q [0]),
    .I1(\g_slice[1].partial_q [1]),
    .I2(\g_slice[1].partial_q [2]),
    .I3(\g_slice[1].partial_q [3]),
    .S0(\g_slice[1].select_q [0]),
    .S1(\g_slice[1].select_q [1]),
    .Z(\g_slice[1].u_output/_1_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \g_slice[1].u_output/_5_  (.I(\g_slice[1].u_output/_1_ ),
    .ZN(\g_slice[1].u_output/_2_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_1 \g_slice[1].u_output/_6_  (.A1(bel_o[1]),
    .A2(\g_slice[1].ce_q ),
    .ZN(\g_slice[1].u_output/_3_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi211_1 \g_slice[1].u_output/_7_  (.A1(\g_slice[1].ce_q ),
    .A2(\g_slice[1].u_output/_2_ ),
    .B(\g_slice[1].u_output/_3_ ),
    .C(\g_slice[1].rst_q ),
    .ZN(\g_slice[1].u_output/_0_ ));
 gf180mcu_fd_sc_mcu9t5v0__dffq_4 \g_slice[1].u_output/_8_  (.D(\g_slice[1].u_output/_0_ ),
    .CLK(clknet_3_6__leaf_clk),
    .Q(bel_o[1]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[2].u_mid/_04_  (.I0(\g_slice[2].u_mid/net92 ),
    .I1(\g_slice[2].u_mid/net79 ),
    .I2(\g_slice[2].u_mid/net87 ),
    .I3(\g_slice[2].u_mid/net63 ),
    .S0(lut_in_q[8]),
    .S1(lut_in_q[9]),
    .Z(\g_slice[2].u_mid/_00_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[2].u_mid/_05_  (.I0(\g_slice[2].u_mid/net93 ),
    .I1(\g_slice[2].u_mid/net80 ),
    .I2(\g_slice[2].u_mid/net88 ),
    .I3(\g_slice[2].u_mid/net66 ),
    .S0(lut_in_q[8]),
    .S1(lut_in_q[9]),
    .Z(\g_slice[2].u_mid/_02_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[2].u_mid/_06_  (.I0(\g_slice[2].u_mid/net96 ),
    .I1(\g_slice[2].u_mid/net83 ),
    .I2(\g_slice[2].u_mid/net91 ),
    .I3(\g_slice[2].u_mid/net77 ),
    .S0(lut_in_q[8]),
    .S1(lut_in_q[9]),
    .Z(\g_slice[2].u_mid/_01_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[2].u_mid/_07_  (.I0(\g_slice[2].u_mid/net94 ),
    .I1(\g_slice[2].u_mid/net81 ),
    .I2(\g_slice[2].u_mid/net89 ),
    .I3(\g_slice[2].u_mid/net67 ),
    .S0(lut_in_q[8]),
    .S1(lut_in_q[9]),
    .Z(\g_slice[2].u_mid/_03_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[2].u_mid/_08_  (.D(\g_slice[2].u_mid/_03_ [0]),
    .CLK(clknet_3_1__leaf_clk),
    .Q(\g_slice[2].partial_q [3]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[2].u_mid/_09_  (.D(\g_slice[2].u_mid/_02_ [0]),
    .CLK(clknet_3_1__leaf_clk),
    .Q(\g_slice[2].partial_q [2]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[2].u_mid/_10_  (.D(\g_slice[2].u_mid/_01_ [0]),
    .CLK(clknet_3_3__leaf_clk),
    .Q(\g_slice[2].partial_q [1]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[2].u_mid/_11_  (.D(\g_slice[2].u_mid/_00_ [0]),
    .CLK(clknet_3_3__leaf_clk),
    .Q(\g_slice[2].partial_q [0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[2].u_mid/_12_  (.D(lut_in_q[10]),
    .CLK(clknet_3_2__leaf_clk),
    .Q(\g_slice[2].select_q [0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[2].u_mid/_13_  (.D(lut_in_q[11]),
    .CLK(clknet_3_2__leaf_clk),
    .Q(\g_slice[2].select_q [1]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[2].u_mid/_14_  (.D(bel_en_q[2]),
    .CLK(clknet_3_2__leaf_clk),
    .Q(\g_slice[2].ce_q ));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[2].u_mid/_15_  (.D(bel_sr_q[2]),
    .CLK(clknet_3_1__leaf_clk),
    .Q(\g_slice[2].rst_q ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold63  (.I(cfg[37]),
    .Z(\g_slice[2].u_mid/net63 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold66  (.I(cfg[45]),
    .Z(\g_slice[2].u_mid/net66 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold67  (.I(cfg[49]),
    .Z(\g_slice[2].u_mid/net67 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold77  (.I(cfg[41]),
    .Z(\g_slice[2].u_mid/net77 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold79  (.I(cfg[35]),
    .Z(\g_slice[2].u_mid/net79 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold80  (.I(cfg[43]),
    .Z(\g_slice[2].u_mid/net80 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold81  (.I(cfg[47]),
    .Z(\g_slice[2].u_mid/net81 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold83  (.I(cfg[39]),
    .Z(\g_slice[2].u_mid/net83 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold87  (.I(cfg[36]),
    .Z(\g_slice[2].u_mid/net87 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold88  (.I(cfg[44]),
    .Z(\g_slice[2].u_mid/net88 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold89  (.I(cfg[48]),
    .Z(\g_slice[2].u_mid/net89 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold91  (.I(cfg[40]),
    .Z(\g_slice[2].u_mid/net91 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold92  (.I(cfg[34]),
    .Z(\g_slice[2].u_mid/net92 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold93  (.I(cfg[42]),
    .Z(\g_slice[2].u_mid/net93 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold94  (.I(cfg[46]),
    .Z(\g_slice[2].u_mid/net94 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_mid/hold96  (.I(cfg[38]),
    .Z(\g_slice[2].u_mid/net96 ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[2].u_output/_4_  (.I0(\g_slice[2].partial_q [0]),
    .I1(\g_slice[2].partial_q [1]),
    .I2(\g_slice[2].partial_q [2]),
    .I3(\g_slice[2].partial_q [3]),
    .S0(\g_slice[2].select_q [0]),
    .S1(\g_slice[2].select_q [1]),
    .Z(\g_slice[2].u_output/_1_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \g_slice[2].u_output/_5_  (.I(\g_slice[2].u_output/_1_ ),
    .ZN(\g_slice[2].u_output/_2_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_1 \g_slice[2].u_output/_6_  (.A1(\g_slice[2].u_output/net9 ),
    .A2(\g_slice[2].ce_q ),
    .ZN(\g_slice[2].u_output/_3_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi211_1 \g_slice[2].u_output/_7_  (.A1(\g_slice[2].ce_q ),
    .A2(\g_slice[2].u_output/_2_ ),
    .B(\g_slice[2].u_output/_3_ ),
    .C(\g_slice[2].rst_q ),
    .ZN(\g_slice[2].u_output/_0_ ));
 gf180mcu_fd_sc_mcu9t5v0__dffq_2 \g_slice[2].u_output/_8_  (.D(\g_slice[2].u_output/_0_ ),
    .CLK(clknet_3_0__leaf_clk),
    .Q(bel_o[2]));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[2].u_output/rebuffer9  (.I(net),
    .Z(\g_slice[2].u_output/net9 ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[3].u_mid/_04_  (.I0(cfg[51]),
    .I1(cfg[52]),
    .I2(cfg[53]),
    .I3(\g_slice[3].u_mid/net70 ),
    .S0(lut_in_q[12]),
    .S1(lut_in_q[13]),
    .Z(\g_slice[3].u_mid/_00_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[3].u_mid/_05_  (.I0(\g_slice[3].u_mid/net95 ),
    .I1(\g_slice[3].u_mid/net82 ),
    .I2(\g_slice[3].u_mid/net90 ),
    .I3(\g_slice[3].u_mid/net76 ),
    .S0(lut_in_q[12]),
    .S1(lut_in_q[13]),
    .Z(\g_slice[3].u_mid/_02_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[3].u_mid/_06_  (.I0(cfg[55]),
    .I1(cfg[56]),
    .I2(cfg[57]),
    .I3(\g_slice[3].u_mid/net61 ),
    .S0(lut_in_q[12]),
    .S1(lut_in_q[13]),
    .Z(\g_slice[3].u_mid/_01_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[3].u_mid/_07_  (.I0(cfg[63]),
    .I1(cfg[64]),
    .I2(cfg[65]),
    .I3(\g_slice[3].u_mid/net68 ),
    .S0(lut_in_q[12]),
    .S1(lut_in_q[13]),
    .Z(\g_slice[3].u_mid/_03_ [0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[3].u_mid/_08_  (.D(\g_slice[3].u_mid/net69 ),
    .CLK(clknet_3_1__leaf_clk),
    .Q(\g_slice[3].partial_q [3]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[3].u_mid/_09_  (.D(\g_slice[3].u_mid/_02_ [0]),
    .CLK(clknet_3_1__leaf_clk),
    .Q(\g_slice[3].partial_q [2]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[3].u_mid/_10_  (.D(\g_slice[3].u_mid/net62 ),
    .CLK(clknet_3_0__leaf_clk),
    .Q(\g_slice[3].partial_q [1]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[3].u_mid/_11_  (.D(\g_slice[3].u_mid/net71 ),
    .CLK(clknet_3_0__leaf_clk),
    .Q(\g_slice[3].partial_q [0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[3].u_mid/_12_  (.D(lut_in_q[14]),
    .CLK(clknet_3_0__leaf_clk),
    .Q(\g_slice[3].select_q [0]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[3].u_mid/_13_  (.D(lut_in_q[15]),
    .CLK(clknet_3_1__leaf_clk),
    .Q(\g_slice[3].select_q [1]));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[3].u_mid/_14_  (.D(bel_en_q[3]),
    .CLK(clknet_3_0__leaf_clk),
    .Q(\g_slice[3].ce_q ));
 gf180mcu_fd_sc_mcu9t5v0__dffq_1 \g_slice[3].u_mid/_15_  (.D(bel_sr_q[3]),
    .CLK(clknet_3_2__leaf_clk),
    .Q(\g_slice[3].rst_q ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[3].u_mid/hold61  (.I(cfg[58]),
    .Z(\g_slice[3].u_mid/net61 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[3].u_mid/hold62  (.I(\g_slice[3].u_mid/_01_ [0]),
    .Z(\g_slice[3].u_mid/net62 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[3].u_mid/hold68  (.I(cfg[66]),
    .Z(\g_slice[3].u_mid/net68 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[3].u_mid/hold69  (.I(\g_slice[3].u_mid/_03_ [0]),
    .Z(\g_slice[3].u_mid/net69 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[3].u_mid/hold70  (.I(cfg[54]),
    .Z(\g_slice[3].u_mid/net70 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[3].u_mid/hold71  (.I(\g_slice[3].u_mid/_00_ [0]),
    .Z(\g_slice[3].u_mid/net71 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[3].u_mid/hold76  (.I(cfg[62]),
    .Z(\g_slice[3].u_mid/net76 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[3].u_mid/hold82  (.I(cfg[60]),
    .Z(\g_slice[3].u_mid/net82 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[3].u_mid/hold90  (.I(cfg[61]),
    .Z(\g_slice[3].u_mid/net90 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \g_slice[3].u_mid/hold95  (.I(cfg[59]),
    .Z(\g_slice[3].u_mid/net95 ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \g_slice[3].u_output/_4_  (.I0(\g_slice[3].partial_q [0]),
    .I1(\g_slice[3].partial_q [1]),
    .I2(\g_slice[3].partial_q [2]),
    .I3(\g_slice[3].partial_q [3]),
    .S0(\g_slice[3].select_q [0]),
    .S1(\g_slice[3].select_q [1]),
    .Z(\g_slice[3].u_output/_1_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \g_slice[3].u_output/_5_  (.I(\g_slice[3].u_output/_1_ ),
    .ZN(\g_slice[3].u_output/_2_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_1 \g_slice[3].u_output/_6_  (.A1(bel_o[3]),
    .A2(\g_slice[3].ce_q ),
    .ZN(\g_slice[3].u_output/_3_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi211_1 \g_slice[3].u_output/_7_  (.A1(\g_slice[3].ce_q ),
    .A2(\g_slice[3].u_output/_2_ ),
    .B(\g_slice[3].u_output/_3_ ),
    .C(\g_slice[3].rst_q ),
    .ZN(\g_slice[3].u_output/_0_ ));
 gf180mcu_fd_sc_mcu9t5v0__dffq_2 \g_slice[3].u_output/_8_  (.D(\g_slice[3].u_output/_0_ ),
    .CLK(clknet_3_1__leaf_clk),
    .Q(bel_o[3]));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold12 (.I(bel_en[2]),
    .Z(net12));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold14 (.I(lut_in[10]),
    .Z(net14));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold16 (.I(lut_in[14]),
    .Z(net16));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold18 (.I(lut_in[9]),
    .Z(net18));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold20 (.I(lut_in[7]),
    .Z(net20));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold22 (.I(lut_in[6]),
    .Z(net22));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold24 (.I(bel_en[1]),
    .Z(net24));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold26 (.I(lut_in[5]),
    .Z(net26));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold28 (.I(lut_in[8]),
    .Z(net28));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold30 (.I(lut_in[13]),
    .Z(net30));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold32 (.I(lut_in[4]),
    .Z(net32));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold34 (.I(lut_in[11]),
    .Z(net34));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold36 (.I(bel_en[3]),
    .Z(net36));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold38 (.I(lut_in[3]),
    .Z(net38));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold40 (.I(lut_in[0]),
    .Z(net40));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold42 (.I(lut_in[12]),
    .Z(net42));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold44 (.I(lut_in[1]),
    .Z(net44));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold46 (.I(lut_in[2]),
    .Z(net46));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold48 (.I(bel_en[0]),
    .Z(net48));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 hold50 (.I(lut_in[15]),
    .Z(net50));
 gf180mcu_fd_sc_mcu9t5v0__buf_4 split (.I(bel_o[2]),
    .Z(net));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_116_  (.I(cfg[74]),
    .ZN(\u_sm/_000_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_118_  (.I0(w_in[2]),
    .I1(bel_o[3]),
    .S(cfg[76]),
    .Z(\u_sm/_002_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_120_  (.A1(bel_o[0]),
    .A2(cfg[74]),
    .Z(\u_sm/_004_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_121_  (.I(cfg[76]),
    .ZN(\u_sm/_005_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_122_  (.A1(\u_sm/_000_ ),
    .A2(\u_sm/_002_ ),
    .B1(\u_sm/_004_ ),
    .B2(\u_sm/_005_ ),
    .ZN(\u_sm/_006_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_125_  (.I0(e_in[2]),
    .I1(bel_o[1]),
    .I2(s_in[2]),
    .I3(\u_sm/net5 ),
    .S0(cfg[76]),
    .S1(cfg[74]),
    .Z(\u_sm/_009_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_126_  (.A1(\u_sm/_009_ ),
    .A2(cfg[75]),
    .ZN(\u_sm/_010_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_127_  (.A1(cfg[75]),
    .A2(\u_sm/_006_ ),
    .B(\u_sm/_010_ ),
    .ZN(n_out[2]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_128_  (.I(cfg[77]),
    .ZN(\u_sm/_011_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_129_  (.I0(w_in[3]),
    .I1(\u_sm/net3 ),
    .S(cfg[79]),
    .Z(\u_sm/_012_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_130_  (.A1(bel_o[0]),
    .A2(cfg[77]),
    .Z(\u_sm/_013_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_131_  (.I(cfg[79]),
    .ZN(\u_sm/_014_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_132_  (.A1(\u_sm/_011_ ),
    .A2(\u_sm/_012_ ),
    .B1(\u_sm/_013_ ),
    .B2(\u_sm/_014_ ),
    .ZN(\u_sm/_015_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_133_  (.I0(e_in[3]),
    .I1(s_in[3]),
    .I2(bel_o[1]),
    .I3(net),
    .S0(cfg[77]),
    .S1(cfg[79]),
    .Z(\u_sm/_016_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_134_  (.A1(\u_sm/_016_ ),
    .A2(cfg[78]),
    .ZN(\u_sm/_017_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_135_  (.A1(cfg[78]),
    .A2(\u_sm/_015_ ),
    .B(\u_sm/_017_ ),
    .ZN(n_out[3]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_136_  (.I(cfg[80]),
    .ZN(\u_sm/_018_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_137_  (.I0(w_in[0]),
    .I1(\u_sm/net3 ),
    .S(cfg[82]),
    .Z(\u_sm/_019_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_138_  (.A1(bel_o[0]),
    .A2(cfg[80]),
    .Z(\u_sm/_020_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_139_  (.I(cfg[82]),
    .ZN(\u_sm/_021_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_140_  (.A1(\u_sm/_018_ ),
    .A2(\u_sm/_019_ ),
    .B1(\u_sm/_020_ ),
    .B2(\u_sm/_021_ ),
    .ZN(\u_sm/_022_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_141_  (.I0(n_in[0]),
    .I1(s_in[0]),
    .I2(bel_o[1]),
    .I3(net),
    .S0(cfg[80]),
    .S1(cfg[82]),
    .Z(\u_sm/_023_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_142_  (.A1(\u_sm/_023_ ),
    .A2(cfg[81]),
    .ZN(\u_sm/_024_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_143_  (.A1(cfg[81]),
    .A2(\u_sm/_022_ ),
    .B(\u_sm/_024_ ),
    .ZN(e_out[0]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_144_  (.I(cfg[83]),
    .ZN(\u_sm/_025_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_145_  (.I0(w_in[1]),
    .I1(\u_sm/net3 ),
    .S(cfg[85]),
    .Z(\u_sm/_026_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_146_  (.A1(bel_o[0]),
    .A2(cfg[83]),
    .Z(\u_sm/_027_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_147_  (.I(cfg[85]),
    .ZN(\u_sm/_028_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_148_  (.A1(\u_sm/_025_ ),
    .A2(\u_sm/_026_ ),
    .B1(\u_sm/_027_ ),
    .B2(\u_sm/_028_ ),
    .ZN(\u_sm/_029_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_149_  (.I0(n_in[1]),
    .I1(s_in[1]),
    .I2(bel_o[1]),
    .I3(net),
    .S0(cfg[83]),
    .S1(cfg[85]),
    .Z(\u_sm/_030_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_150_  (.A1(\u_sm/_030_ ),
    .A2(cfg[84]),
    .ZN(\u_sm/_031_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_151_  (.A1(cfg[84]),
    .A2(\u_sm/_029_ ),
    .B(\u_sm/_031_ ),
    .ZN(e_out[1]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_152_  (.I(cfg[86]),
    .ZN(\u_sm/_032_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_153_  (.I0(w_in[2]),
    .I1(\u_sm/net3 ),
    .S(cfg[88]),
    .Z(\u_sm/_033_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_154_  (.A1(bel_o[0]),
    .A2(cfg[86]),
    .Z(\u_sm/_034_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_155_  (.I(cfg[88]),
    .ZN(\u_sm/_035_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_156_  (.A1(\u_sm/_032_ ),
    .A2(\u_sm/_033_ ),
    .B1(\u_sm/_034_ ),
    .B2(\u_sm/_035_ ),
    .ZN(\u_sm/_036_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_157_  (.I0(n_in[2]),
    .I1(bel_o[1]),
    .I2(s_in[2]),
    .I3(net),
    .S0(cfg[88]),
    .S1(cfg[86]),
    .Z(\u_sm/_037_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_158_  (.A1(\u_sm/_037_ ),
    .A2(cfg[87]),
    .ZN(\u_sm/_038_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_159_  (.A1(cfg[87]),
    .A2(\u_sm/_036_ ),
    .B(\u_sm/_038_ ),
    .ZN(e_out[2]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_160_  (.I(cfg[89]),
    .ZN(\u_sm/_039_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_161_  (.I0(w_in[3]),
    .I1(\u_sm/net3 ),
    .S(cfg[91]),
    .Z(\u_sm/_040_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_162_  (.A1(bel_o[0]),
    .A2(cfg[89]),
    .Z(\u_sm/_041_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_163_  (.I(cfg[91]),
    .ZN(\u_sm/_042_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_164_  (.A1(\u_sm/_039_ ),
    .A2(\u_sm/_040_ ),
    .B1(\u_sm/_041_ ),
    .B2(\u_sm/_042_ ),
    .ZN(\u_sm/_043_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_165_  (.I0(n_in[3]),
    .I1(s_in[3]),
    .I2(bel_o[1]),
    .I3(\u_sm/net4 ),
    .S0(cfg[89]),
    .S1(cfg[91]),
    .Z(\u_sm/_044_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_166_  (.A1(\u_sm/_044_ ),
    .A2(cfg[90]),
    .ZN(\u_sm/_045_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_167_  (.A1(cfg[90]),
    .A2(\u_sm/_043_ ),
    .B(\u_sm/_045_ ),
    .ZN(e_out[3]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_168_  (.I(cfg[92]),
    .ZN(\u_sm/_046_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_169_  (.I0(w_in[0]),
    .I1(\u_sm/net3 ),
    .S(cfg[94]),
    .Z(\u_sm/_047_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_170_  (.A1(bel_o[0]),
    .A2(cfg[92]),
    .Z(\u_sm/_048_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_171_  (.I(cfg[94]),
    .ZN(\u_sm/_049_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_172_  (.A1(\u_sm/_046_ ),
    .A2(\u_sm/_047_ ),
    .B1(\u_sm/_048_ ),
    .B2(\u_sm/_049_ ),
    .ZN(\u_sm/_050_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_173_  (.I0(n_in[0]),
    .I1(e_in[0]),
    .I2(bel_o[1]),
    .I3(net),
    .S0(cfg[92]),
    .S1(cfg[94]),
    .Z(\u_sm/_051_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_174_  (.A1(\u_sm/_051_ ),
    .A2(cfg[93]),
    .ZN(\u_sm/_052_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_175_  (.A1(cfg[93]),
    .A2(\u_sm/_050_ ),
    .B(\u_sm/_052_ ),
    .ZN(s_out[0]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_176_  (.I(cfg[95]),
    .ZN(\u_sm/_053_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_177_  (.I0(w_in[1]),
    .I1(\u_sm/net3 ),
    .S(cfg[97]),
    .Z(\u_sm/_054_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_178_  (.A1(bel_o[0]),
    .A2(cfg[95]),
    .Z(\u_sm/_055_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_179_  (.I(cfg[97]),
    .ZN(\u_sm/_056_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_180_  (.A1(\u_sm/_053_ ),
    .A2(\u_sm/_054_ ),
    .B1(\u_sm/_055_ ),
    .B2(\u_sm/_056_ ),
    .ZN(\u_sm/_057_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_181_  (.I0(n_in[1]),
    .I1(e_in[1]),
    .I2(bel_o[1]),
    .I3(\u_sm/net5 ),
    .S0(cfg[95]),
    .S1(cfg[97]),
    .Z(\u_sm/_058_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_182_  (.A1(\u_sm/_058_ ),
    .A2(cfg[96]),
    .ZN(\u_sm/_059_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_183_  (.A1(cfg[96]),
    .A2(\u_sm/_057_ ),
    .B(\u_sm/_059_ ),
    .ZN(s_out[1]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_184_  (.I(cfg[98]),
    .ZN(\u_sm/_060_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_185_  (.I0(w_in[2]),
    .I1(\u_sm/net3 ),
    .S(cfg[100]),
    .Z(\u_sm/_061_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_186_  (.A1(bel_o[0]),
    .A2(cfg[98]),
    .Z(\u_sm/_062_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_187_  (.I(cfg[100]),
    .ZN(\u_sm/_063_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_188_  (.A1(\u_sm/_060_ ),
    .A2(\u_sm/_061_ ),
    .B1(\u_sm/_062_ ),
    .B2(\u_sm/_063_ ),
    .ZN(\u_sm/_064_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_189_  (.I0(n_in[2]),
    .I1(bel_o[1]),
    .I2(e_in[2]),
    .I3(\u_sm/net5 ),
    .S0(cfg[100]),
    .S1(cfg[98]),
    .Z(\u_sm/_065_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_190_  (.A1(\u_sm/_065_ ),
    .A2(cfg[99]),
    .ZN(\u_sm/_066_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_191_  (.A1(cfg[99]),
    .A2(\u_sm/_064_ ),
    .B(\u_sm/_066_ ),
    .ZN(s_out[2]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_192_  (.I(cfg[101]),
    .ZN(\u_sm/_067_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_193_  (.I0(w_in[3]),
    .I1(\u_sm/net3 ),
    .S(cfg[103]),
    .Z(\u_sm/_068_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_194_  (.A1(bel_o[0]),
    .A2(cfg[101]),
    .Z(\u_sm/_069_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_195_  (.I(cfg[103]),
    .ZN(\u_sm/_070_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_196_  (.A1(\u_sm/_067_ ),
    .A2(\u_sm/_068_ ),
    .B1(\u_sm/_069_ ),
    .B2(\u_sm/_070_ ),
    .ZN(\u_sm/_071_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_197_  (.I0(n_in[3]),
    .I1(e_in[3]),
    .I2(bel_o[1]),
    .I3(net),
    .S0(cfg[101]),
    .S1(cfg[103]),
    .Z(\u_sm/_072_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_198_  (.A1(\u_sm/_072_ ),
    .A2(cfg[102]),
    .ZN(\u_sm/_073_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_199_  (.A1(cfg[102]),
    .A2(\u_sm/_071_ ),
    .B(\u_sm/_073_ ),
    .ZN(s_out[3]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_200_  (.I(cfg[104]),
    .ZN(\u_sm/_074_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_201_  (.I0(s_in[0]),
    .I1(\u_sm/net3 ),
    .S(cfg[106]),
    .Z(\u_sm/_075_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_202_  (.A1(bel_o[0]),
    .A2(cfg[104]),
    .Z(\u_sm/_076_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_203_  (.I(cfg[106]),
    .ZN(\u_sm/_077_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_204_  (.A1(\u_sm/_075_ ),
    .A2(\u_sm/_074_ ),
    .B1(\u_sm/_076_ ),
    .B2(\u_sm/_077_ ),
    .ZN(\u_sm/_078_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_205_  (.I0(n_in[0]),
    .I1(e_in[0]),
    .I2(bel_o[1]),
    .I3(\u_sm/net4 ),
    .S0(cfg[104]),
    .S1(cfg[106]),
    .Z(\u_sm/_079_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_206_  (.A1(\u_sm/_079_ ),
    .A2(cfg[105]),
    .ZN(\u_sm/_080_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_207_  (.A1(\u_sm/_078_ ),
    .A2(cfg[105]),
    .B(\u_sm/_080_ ),
    .ZN(w_out[0]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_208_  (.I(cfg[107]),
    .ZN(\u_sm/_081_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_209_  (.I0(s_in[1]),
    .I1(\u_sm/net3 ),
    .S(cfg[109]),
    .Z(\u_sm/_082_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_210_  (.A1(bel_o[0]),
    .A2(cfg[107]),
    .Z(\u_sm/_083_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_211_  (.I(cfg[109]),
    .ZN(\u_sm/_084_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_212_  (.A1(\u_sm/_082_ ),
    .A2(\u_sm/_081_ ),
    .B1(\u_sm/_083_ ),
    .B2(\u_sm/_084_ ),
    .ZN(\u_sm/_085_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_213_  (.I0(n_in[1]),
    .I1(e_in[1]),
    .I2(bel_o[1]),
    .I3(\u_sm/net4 ),
    .S0(cfg[107]),
    .S1(cfg[109]),
    .Z(\u_sm/_086_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_214_  (.A1(\u_sm/_086_ ),
    .A2(cfg[108]),
    .ZN(\u_sm/_087_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_215_  (.A1(\u_sm/_085_ ),
    .A2(cfg[108]),
    .B(\u_sm/_087_ ),
    .ZN(w_out[1]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_216_  (.I(cfg[110]),
    .ZN(\u_sm/_088_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_217_  (.I0(s_in[2]),
    .I1(\u_sm/net3 ),
    .S(cfg[112]),
    .Z(\u_sm/_089_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_218_  (.A1(bel_o[0]),
    .A2(cfg[110]),
    .Z(\u_sm/_090_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_219_  (.I(cfg[112]),
    .ZN(\u_sm/_091_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_220_  (.A1(\u_sm/_088_ ),
    .A2(\u_sm/_089_ ),
    .B1(\u_sm/_090_ ),
    .B2(\u_sm/_091_ ),
    .ZN(\u_sm/_092_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_221_  (.I0(n_in[2]),
    .I1(bel_o[1]),
    .I2(e_in[2]),
    .I3(\u_sm/net4 ),
    .S0(cfg[112]),
    .S1(cfg[110]),
    .Z(\u_sm/_093_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_222_  (.A1(\u_sm/_093_ ),
    .A2(cfg[111]),
    .ZN(\u_sm/_094_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_223_  (.A1(cfg[111]),
    .A2(\u_sm/_092_ ),
    .B(\u_sm/_094_ ),
    .ZN(w_out[2]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_224_  (.I(cfg[113]),
    .ZN(\u_sm/_095_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_225_  (.I0(s_in[3]),
    .I1(\u_sm/net3 ),
    .S(cfg[115]),
    .Z(\u_sm/_096_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_226_  (.A1(bel_o[0]),
    .A2(cfg[113]),
    .Z(\u_sm/_097_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_227_  (.I(cfg[115]),
    .ZN(\u_sm/_098_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_228_  (.A1(\u_sm/_096_ ),
    .A2(\u_sm/_095_ ),
    .B1(\u_sm/_097_ ),
    .B2(\u_sm/_098_ ),
    .ZN(\u_sm/_099_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_229_  (.I0(n_in[3]),
    .I1(e_in[3]),
    .I2(bel_o[1]),
    .I3(\u_sm/net4 ),
    .S0(cfg[113]),
    .S1(cfg[115]),
    .Z(\u_sm/_100_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_230_  (.A1(\u_sm/_100_ ),
    .A2(cfg[114]),
    .ZN(\u_sm/_101_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_231_  (.A1(cfg[114]),
    .A2(\u_sm/_099_ ),
    .B(\u_sm/_101_ ),
    .ZN(w_out[3]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_232_  (.I0(n_in[0]),
    .I1(e_in[0]),
    .I2(s_in[0]),
    .I3(w_in[0]),
    .S0(cfg[116]),
    .S1(\u_sm/net39 ),
    .Z(lut_in[0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_233_  (.I0(n_in[1]),
    .I1(e_in[1]),
    .I2(s_in[1]),
    .I3(w_in[1]),
    .S0(cfg[118]),
    .S1(\u_sm/net43 ),
    .Z(lut_in[1]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_234_  (.I0(n_in[2]),
    .I1(e_in[2]),
    .I2(s_in[2]),
    .I3(w_in[2]),
    .S0(cfg[120]),
    .S1(\u_sm/net45 ),
    .Z(lut_in[2]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_235_  (.I0(n_in[3]),
    .I1(e_in[3]),
    .I2(s_in[3]),
    .I3(w_in[3]),
    .S0(cfg[122]),
    .S1(\u_sm/net37 ),
    .Z(lut_in[3]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_236_  (.I0(n_in[0]),
    .I1(e_in[0]),
    .I2(s_in[0]),
    .I3(w_in[0]),
    .S0(cfg[124]),
    .S1(\u_sm/net31 ),
    .Z(lut_in[4]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_237_  (.I0(n_in[1]),
    .I1(e_in[1]),
    .I2(s_in[1]),
    .I3(w_in[1]),
    .S0(cfg[126]),
    .S1(\u_sm/net25 ),
    .Z(lut_in[5]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_238_  (.I(cfg[72]),
    .ZN(\u_sm/_102_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_239_  (.I0(s_in[1]),
    .I1(net),
    .S(cfg[73]),
    .Z(\u_sm/_103_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_240_  (.A1(bel_o[0]),
    .A2(cfg[72]),
    .Z(\u_sm/_104_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_241_  (.I(cfg[73]),
    .ZN(\u_sm/_105_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_242_  (.A1(\u_sm/_102_ ),
    .A2(\u_sm/_103_ ),
    .B1(\u_sm/_104_ ),
    .B2(\u_sm/_105_ ),
    .ZN(\u_sm/_106_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_243_  (.I0(e_in[1]),
    .I1(w_in[1]),
    .I2(bel_o[1]),
    .I3(bel_o[3]),
    .S0(cfg[72]),
    .S1(cfg[73]),
    .Z(\u_sm/_107_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_244_  (.A1(cfg[71]),
    .A2(\u_sm/_107_ ),
    .ZN(\u_sm/_108_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_245_  (.A1(cfg[71]),
    .A2(\u_sm/_106_ ),
    .B(\u_sm/_108_ ),
    .ZN(n_out[1]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_246_  (.I0(n_in[2]),
    .I1(e_in[2]),
    .I2(s_in[2]),
    .I3(w_in[2]),
    .S0(cfg[128]),
    .S1(\u_sm/net21 ),
    .Z(lut_in[6]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_247_  (.I0(n_in[3]),
    .I1(e_in[3]),
    .I2(s_in[3]),
    .I3(w_in[3]),
    .S0(cfg[130]),
    .S1(\u_sm/net19 ),
    .Z(lut_in[7]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_248_  (.I0(n_in[0]),
    .I1(e_in[0]),
    .I2(s_in[0]),
    .I3(w_in[0]),
    .S0(cfg[132]),
    .S1(\u_sm/net27 ),
    .Z(lut_in[8]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_249_  (.I0(n_in[1]),
    .I1(e_in[1]),
    .I2(s_in[1]),
    .I3(w_in[1]),
    .S0(cfg[134]),
    .S1(\u_sm/net17 ),
    .Z(lut_in[9]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_250_  (.I0(n_in[2]),
    .I1(e_in[2]),
    .I2(s_in[2]),
    .I3(w_in[2]),
    .S0(\u_sm/net85 ),
    .S1(\u_sm/net13 ),
    .Z(lut_in[10]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_251_  (.I0(n_in[3]),
    .I1(e_in[3]),
    .I2(s_in[3]),
    .I3(w_in[3]),
    .S0(cfg[138]),
    .S1(\u_sm/net33 ),
    .Z(lut_in[11]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_252_  (.I0(n_in[0]),
    .I1(e_in[0]),
    .I2(s_in[0]),
    .I3(w_in[0]),
    .S0(cfg[140]),
    .S1(\u_sm/net41 ),
    .Z(lut_in[12]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_253_  (.I0(n_in[1]),
    .I1(e_in[1]),
    .I2(s_in[1]),
    .I3(w_in[1]),
    .S0(cfg[142]),
    .S1(\u_sm/net29 ),
    .Z(lut_in[13]));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_254_  (.I(cfg[68]),
    .ZN(\u_sm/_109_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux2_1 \u_sm/_255_  (.I0(w_in[0]),
    .I1(bel_o[3]),
    .S(cfg[70]),
    .Z(\u_sm/_110_ ));
 gf180mcu_fd_sc_mcu9t5v0__and2_1 \u_sm/_256_  (.A1(bel_o[0]),
    .A2(cfg[68]),
    .Z(\u_sm/_111_ ));
 gf180mcu_fd_sc_mcu9t5v0__clkinv_1 \u_sm/_257_  (.I(cfg[70]),
    .ZN(\u_sm/_112_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi22_1 \u_sm/_258_  (.A1(\u_sm/_109_ ),
    .A2(\u_sm/_110_ ),
    .B1(\u_sm/_111_ ),
    .B2(\u_sm/_112_ ),
    .ZN(\u_sm/_113_ ));
 gf180mcu_fd_sc_mcu9t5v0__mux4_2 \u_sm/_259_  (.I0(e_in[0]),
    .I1(s_in[0]),
    .I2(bel_o[1]),
    .I3(\u_sm/net4 ),
    .S0(cfg[68]),
    .S1(cfg[70]),
    .Z(\u_sm/_114_ ));
 gf180mcu_fd_sc_mcu9t5v0__nor2_2 \u_sm/_260_  (.A1(\u_sm/_114_ ),
    .A2(cfg[69]),
    .ZN(\u_sm/_115_ ));
 gf180mcu_fd_sc_mcu9t5v0__aoi21_1 \u_sm/_261_  (.A1(cfg[69]),
    .A2(\u_sm/_113_ ),
    .B(\u_sm/_115_ ),
    .ZN(n_out[0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_262_  (.I0(n_in[2]),
    .I1(e_in[2]),
    .I2(s_in[2]),
    .I3(w_in[2]),
    .S0(\u_sm/net86 ),
    .S1(\u_sm/net15 ),
    .Z(lut_in[14]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_263_  (.I0(n_in[3]),
    .I1(e_in[3]),
    .I2(s_in[3]),
    .I3(w_in[3]),
    .S0(cfg[146]),
    .S1(\u_sm/net49 ),
    .Z(lut_in[15]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_264_  (.I0(n_in[0]),
    .I1(e_in[0]),
    .I2(s_in[0]),
    .I3(w_in[0]),
    .S0(cfg[148]),
    .S1(\u_sm/net78 ),
    .Z(bel_sr[0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_265_  (.I0(n_in[0]),
    .I1(e_in[0]),
    .I2(s_in[0]),
    .I3(w_in[0]),
    .S0(cfg[150]),
    .S1(\u_sm/net47 ),
    .Z(bel_en[0]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_266_  (.I0(n_in[1]),
    .I1(e_in[1]),
    .I2(s_in[1]),
    .I3(w_in[1]),
    .S0(cfg[152]),
    .S1(\u_sm/net23 ),
    .Z(bel_en[1]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_267_  (.I0(n_in[2]),
    .I1(e_in[2]),
    .I2(s_in[2]),
    .I3(w_in[2]),
    .S0(\u_sm/net84 ),
    .S1(\u_sm/net11 ),
    .Z(bel_en[2]));
 gf180mcu_fd_sc_mcu9t5v0__mux4_1 \u_sm/_268_  (.I0(n_in[3]),
    .I1(e_in[3]),
    .I2(s_in[3]),
    .I3(w_in[3]),
    .S0(cfg[156]),
    .S1(\u_sm/net35 ),
    .Z(bel_en[3]));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold11  (.I(cfg[155]),
    .Z(\u_sm/net11 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold13  (.I(cfg[137]),
    .Z(\u_sm/net13 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold15  (.I(cfg[145]),
    .Z(\u_sm/net15 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold17  (.I(cfg[135]),
    .Z(\u_sm/net17 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold19  (.I(cfg[131]),
    .Z(\u_sm/net19 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold21  (.I(cfg[129]),
    .Z(\u_sm/net21 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold23  (.I(cfg[153]),
    .Z(\u_sm/net23 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold25  (.I(cfg[127]),
    .Z(\u_sm/net25 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold27  (.I(cfg[133]),
    .Z(\u_sm/net27 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold29  (.I(cfg[143]),
    .Z(\u_sm/net29 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold31  (.I(cfg[125]),
    .Z(\u_sm/net31 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold33  (.I(cfg[139]),
    .Z(\u_sm/net33 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold35  (.I(cfg[157]),
    .Z(\u_sm/net35 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold37  (.I(cfg[123]),
    .Z(\u_sm/net37 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold39  (.I(cfg[117]),
    .Z(\u_sm/net39 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold41  (.I(cfg[141]),
    .Z(\u_sm/net41 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold43  (.I(cfg[119]),
    .Z(\u_sm/net43 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold45  (.I(cfg[121]),
    .Z(\u_sm/net45 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold47  (.I(cfg[151]),
    .Z(\u_sm/net47 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold49  (.I(cfg[147]),
    .Z(\u_sm/net49 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold78  (.I(cfg[149]),
    .Z(\u_sm/net78 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold84  (.I(cfg[154]),
    .Z(\u_sm/net84 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold85  (.I(cfg[136]),
    .Z(\u_sm/net85 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_1 \u_sm/hold86  (.I(cfg[144]),
    .Z(\u_sm/net86 ));
 gf180mcu_fd_sc_mcu9t5v0__clkbuf_3 \u_sm/place3  (.I(bel_o[3]),
    .Z(\u_sm/net3 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_4 \u_sm/rebuffer4  (.I(bel_o[2]),
    .Z(\u_sm/net4 ));
 gf180mcu_fd_sc_mcu9t5v0__buf_2 \u_sm/rebuffer5  (.I(bel_o[2]),
    .Z(\u_sm/net5 ));
endmodule
