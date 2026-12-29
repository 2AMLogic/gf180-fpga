# ADR-0007 timing measurements for issues #380 and #388

Every route is graded with a 20 ns ideal clock, zero input and output delays, and all 15 pre-registered corners. All configuration ports are timed. Slacks are in ns.

## 9-track repair sweep

A corner passes when setup and hold each have nonnegative slack, zero TNS and zero violations.

| Run | LEF pass | SPEF pass | Hot 1.62 V SPEF setup | Cold 1.62 V SPEF setup | Minimum SPEF hold |
| --- | --- | --- | --- | --- | --- |
| [9t-228x28](#9t-228x28) | 15/15 | 13/15 | -0.55363 | -0.06604 | +0.03515 |
| [9t-388-hold025](#9t-388-hold025) | 15/15 | 13/15 | -0.53884 | -0.05386 | +0.03497 |
| [9t-388-nobuf1](#9t-388-nobuf1) | 15/15 | 13/15 | -0.52159 | -0.00345 | +0.03491 |
| [9t-388-launch2](#9t-388-launch2) | 15/15 | 15/15 | +1.94974 | +2.57477 | +0.03328 |
| [9t-388-setup2](#9t-388-setup2) | CTS failed | — | — | — | — |
| [9t-388-setup05](#9t-388-setup05) | 15/15 | 14/15 | -0.26066 | +0.24371 | +0.03500 |

## 9t-380-control

[P&R request](../item5-stepa/requests/par-9t-380-control.request.json) · [Route](../item5-stepa/reports/9t-380-control/par.json) · [LEF STA](../item5-stepa/reports/9t-380-control/sta-lef-only.report.json) · [SPEF STA](../item5-stepa/reports/9t-380-control/sta-spef.report.json) · [Stage paths](../item5-stepa/reports/9t-380-control/anatomy)

Core 14464.80 µm², die 17146.10 µm², utilization 83.32%. Route DRC, antenna violations and unrouted nets are all zero. The routed netlist has 20 delay cells.

OpenROAD skipped `LEF58_EOLENCLOSURE` on Via1, Via2, Via3, Via4.

All 445 design nets carry extracted capacitance, all 193 pins match the SPEF ports, and every corner has zero reader warnings. Floating clock-load outputs are `clkload0/ZN`.

**Step B gate unmet.** `stage1-port` 20 violating endpoint(s) at `ss_125C_1v62` (lef) · `stage1-port` 20 violating endpoint(s) at `ss_125C_1v62` (spef) · `stage1-port` 20 violating endpoint(s) at `ss_n40C_1v62` (spef)

Each slack is followed by its violating endpoint count in parentheses.

| Corner | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| ff_125C_1v98 | +14.36310 (0) | +0.09928 (0) | +13.84340 (0) | +0.12003 (0) |
| ff_125C_3v60 | +17.12730 (0) | +0.05737 (0) | +16.85220 (0) | +0.06976 (0) |
| ff_125C_5v50 | +17.91600 (0) | +0.04460 (0) | +17.72830 (0) | +0.05476 (0) |
| ff_n40C_1v98 | +15.97860 (0) | +0.06668 (0) | +15.54970 (0) | +0.08171 (0) |
| ff_n40C_3v60 | +18.09330 (0) | +0.03682 (0) | +17.90240 (0) | +0.04554 (0) |
| ff_n40C_5v50 | +18.59390 (0) | +0.02831 (0) | +18.45590 (0) | +0.03535 (0) |
| ss_125C_1v62 | -1.19700 (24) | +0.30009 (0) | -3.48647 (24) | +0.36183 (0) |
| ss_125C_3v00 | +13.24460 (0) | +0.11928 (0) | +12.59090 (0) | +0.14420 (0) |
| ss_125C_4v50 | +15.77540 (0) | +0.08275 (0) | +15.37900 (0) | +0.10012 (0) |
| ss_n40C_1v62 | +0.22732 (0) | +0.22773 (0) | -1.20142 (24) | +0.27877 (0) |
| ss_n40C_3v00 | +15.47530 (0) | +0.07940 (0) | +15.01470 (0) | +0.09669 (0) |
| ss_n40C_4v50 | +17.20820 (0) | +0.05494 (0) | +16.92770 (0) | +0.06700 (0) |
| tt_025C_1v80 | +11.34260 (0) | +0.13006 (0) | +10.41210 (0) | +0.15915 (0) |
| tt_025C_3v30 | +16.65190 (0) | +0.06219 (0) | +16.31490 (0) | +0.07549 (0) |
| tt_025C_5v00 | +17.75190 (0) | +0.04536 (0) | +17.52840 (0) | +0.05563 (0) |

### Minimum slack per stage across 15 corners

| Stage | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| stage1-port | -0.999080 (ss_125C_1v62) | +0.165951 (ff_n40C_5v50) | -2.429523 (ss_125C_1v62) | +0.190001 (ff_n40C_5v50) |
| stage1-loop | no path | no path | no path | no path |
| lut | -1.197003 (ss_125C_1v62) | +0.345368 (ff_n40C_5v50) | -3.486468 (ss_125C_1v62) | +0.370349 (ff_n40C_5v50) |
| lut-cfg | +5.334210 (ss_125C_1v62) | +0.366968 (ff_n40C_5v50) | +3.268601 (ss_125C_1v62) | +0.435373 (ff_n40C_5v50) |
| output | +4.869587 (ss_125C_1v62) | +0.800006 (ff_n40C_5v50) | +2.913792 (ss_125C_1v62) | +0.918534 (ff_n40C_5v50) |
| track-hop | +10.560444 (ss_125C_1v62) | +0.028310 (ff_n40C_5v50) | +9.119626 (ss_125C_1v62) | +0.035353 (ff_n40C_5v50) |

## 9t-380-nodly

[P&R request](../item5-stepa/requests/par-9t-380-nodly.request.json) · [Route](../item5-stepa/reports/9t-380-nodly/par.json) · [LEF STA](../item5-stepa/reports/9t-380-nodly/sta-lef-only.report.json) · [SPEF STA](../item5-stepa/reports/9t-380-nodly/sta-spef.report.json) · [Stage paths](../item5-stepa/reports/9t-380-nodly/anatomy)

Core 14464.80 µm², die 17146.10 µm², utilization 82.95%. Route DRC, antenna violations and unrouted nets are all zero. The routed netlist has 0 delay cells.

OpenROAD skipped `LEF58_EOLENCLOSURE` on Via1, Via2, Via3, Via4.

All 469 design nets carry extracted capacitance, all 193 pins match the SPEF ports, and every corner has zero reader warnings. Floating clock-load outputs are `clkload0/ZN`.

**Step B gate met.**

Each slack is followed by its violating endpoint count in parentheses.

| Corner | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| ff_125C_1v98 | +14.41880 (0) | +0.09928 (0) | +13.95290 (0) | +0.12346 (0) |
| ff_125C_3v60 | +17.14630 (0) | +0.05737 (0) | +16.93970 (0) | +0.07181 (0) |
| ff_125C_5v50 | +17.94660 (0) | +0.04460 (0) | +17.79360 (0) | +0.05644 (0) |
| ff_n40C_1v98 | +16.01410 (0) | +0.06668 (0) | +15.66920 (0) | +0.08419 (0) |
| ff_n40C_3v60 | +18.10550 (0) | +0.03682 (0) | +17.96420 (0) | +0.04699 (0) |
| ff_n40C_5v50 | +18.60850 (0) | +0.02831 (0) | +18.50360 (0) | +0.03652 (0) |
| ss_125C_1v62 | -1.01990 (4) | +0.30009 (0) | -2.84567 (4) | +0.37200 (0) |
| ss_125C_3v00 | +13.29480 (0) | +0.11928 (0) | +12.78810 (0) | +0.14832 (0) |
| ss_125C_4v50 | +15.81290 (0) | +0.08275 (0) | +15.50570 (0) | +0.10300 (0) |
| ss_n40C_1v62 | +1.27638 (0) | +0.22773 (0) | -0.55595 (4) | +0.28724 (0) |
| ss_n40C_3v00 | +15.50810 (0) | +0.07940 (0) | +15.15970 (0) | +0.09955 (0) |
| ss_n40C_4v50 | +17.23330 (0) | +0.05494 (0) | +17.01880 (0) | +0.06899 (0) |
| tt_025C_1v80 | +11.42370 (0) | +0.13006 (0) | +10.67760 (0) | +0.16393 (0) |
| tt_025C_3v30 | +16.67800 (0) | +0.06219 (0) | +16.41630 (0) | +0.07769 (0) |
| tt_025C_5v00 | +17.77150 (0) | +0.04536 (0) | +17.59960 (0) | +0.05732 (0) |

### Minimum slack per stage across 15 corners

| Stage | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| stage1-port | +9.825156 (ss_125C_1v62) | +0.165951 (ff_n40C_5v50) | +9.545868 (ss_125C_1v62) | +0.198499 (ff_n40C_5v50) |
| stage1-loop | no path | no path | no path | no path |
| lut | -1.019895 (ss_125C_1v62) | +0.345227 (ff_n40C_5v50) | -2.845669 (ss_125C_1v62) | +0.369623 (ff_n40C_5v50) |
| lut-cfg | +5.362716 (ss_125C_1v62) | +0.379988 (ff_n40C_5v50) | +3.801574 (ss_125C_1v62) | +0.441922 (ff_n40C_5v50) |
| output | +4.025555 (ss_125C_1v62) | +0.766046 (ff_n40C_5v50) | +2.591795 (ss_125C_1v62) | +0.903612 (ff_n40C_5v50) |
| track-hop | +10.560444 (ss_125C_1v62) | +0.028310 (ff_n40C_5v50) | +9.666597 (ss_125C_1v62) | +0.036517 (ff_n40C_5v50) |

## 7t-212x30

[P&R request](requests/par-7t-212x30.request.json) · [Route](reports/7t-212x30/par.json) · [LEF STA](reports/7t-212x30/sta-lef-only.report.json) · [SPEF STA](reports/7t-212x30/sta-spef.report.json) · [Stage paths](reports/7t-212x30/anatomy)

Core 13961.50 µm², die 16297.20 µm², utilization 81.21%. Route DRC, antenna violations and unrouted nets are all zero. The routed netlist has 0 delay cells.

OpenROAD skipped `LEF58_EOLENCLOSURE` on Via1, Via2, Via3, Via4.

All 431 design nets carry extracted capacitance, all 193 pins match the SPEF ports, and every corner has zero reader warnings. Floating clock-load outputs are `clkload0/ZN`, `clkload1/ZN`, `clkload2/ZN`, `clkload3/ZN`, `clkload4/ZN`, `clkload5/ZN`, `clkload6/ZN`.

**LEF closure** — 15/15 corners pass setup and hold.

**SPEF closure** — 13/15 corners pass setup and hold.

Each slack is followed by its violating endpoint count in parentheses.

| Corner | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| ff_125C_1v98 | +15.32310 (0) | +0.10711 (0) | +14.97580 (0) | +0.13126 (0) |
| ff_125C_3v60 | +17.59420 (0) | +0.06248 (0) | +17.38740 (0) | +0.07641 (0) |
| ff_125C_5v50 | +18.28520 (0) | +0.04891 (0) | +18.08250 (0) | +0.06013 (0) |
| ff_n40C_1v98 | +16.50800 (0) | +0.07248 (0) | +16.22550 (0) | +0.08966 (0) |
| ff_n40C_3v60 | +18.35730 (0) | +0.04028 (0) | +18.19020 (0) | +0.04996 (0) |
| ff_n40C_5v50 | +18.80670 (0) | +0.03117 (0) | +18.64740 (0) | +0.03890 (0) |
| ss_125C_1v62 | +0.36987 (0) | +0.33398 (0) | -1.05641 (20) | +0.40639 (0) |
| ss_125C_3v00 | +13.96180 (0) | +0.13445 (0) | +13.56000 (0) | +0.16321 (0) |
| ss_125C_4v50 | +16.25650 (0) | +0.09278 (0) | +15.92510 (0) | +0.11332 (0) |
| ss_n40C_1v62 | +1.11405 (0) | +0.25407 (0) | -0.54509 (16) | +0.31436 (0) |
| ss_n40C_3v00 | +15.81780 (0) | +0.08924 (0) | +15.51170 (0) | +0.10959 (0) |
| ss_n40C_4v50 | +17.44910 (0) | +0.06206 (0) | +17.17530 (0) | +0.07602 (0) |
| tt_025C_1v80 | +12.37110 (0) | +0.14372 (0) | +11.72720 (0) | +0.17669 (0) |
| tt_025C_3v30 | +17.05980 (0) | +0.06820 (0) | +16.83650 (0) | +0.08392 (0) |
| tt_025C_5v00 | +18.04000 (0) | +0.05038 (0) | +17.82160 (0) | +0.06204 (0) |

### Minimum slack per stage across 15 corners

| Stage | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| stage1-port | +7.479487 (ss_125C_1v62) | +0.127861 (ff_n40C_5v50) | +5.344870 (ss_125C_1v62) | +0.151294 (ff_n40C_5v50) |
| stage1-loop | no path | no path | no path | no path |
| lut-level1 | +0.939805 (ss_125C_1v62) | +0.667562 (ff_n40C_5v50) | -1.056406 (ss_125C_1v62) | +0.749575 (ff_n40C_5v50) |
| lut-cfg | +9.413857 (ss_n40C_1v62) | +0.235481 (ff_n40C_5v50) | +8.626369 (ss_125C_1v62) | +0.251558 (ff_n40C_5v50) |
| mid-align | +10.492429 (ss_125C_1v62) | +0.323242 (ff_n40C_5v50) | +9.853745 (ss_125C_1v62) | +0.335087 (ff_n40C_5v50) |
| lut-level2 | +0.369869 (ss_125C_1v62) | +0.709553 (ff_n40C_5v50) | -0.723977 (ss_125C_1v62) | +0.773816 (ff_n40C_5v50) |
| bel-ce | +4.601868 (ss_125C_1v62) | +0.479023 (ff_n40C_5v50) | +2.867949 (ss_125C_1v62) | +0.526406 (ff_n40C_5v50) |
| bel-sr | +7.222216 (ss_125C_1v62) | +0.475073 (ff_n40C_5v50) | +6.012415 (ss_125C_1v62) | +0.512840 (ff_n40C_5v50) |
| bel-feedback | +2.635800 (ss_125C_1v62) | +0.625483 (ff_n40C_5v50) | +0.836479 (ss_125C_1v62) | +0.723475 (ff_n40C_5v50) |
| output | +2.211630 (ss_125C_1v62) | +0.972040 (ff_n40C_5v50) | +0.597554 (ss_125C_1v62) | +1.054819 (ff_n40C_5v50) |
| track-hop | +9.147841 (ss_125C_1v62) | +0.031165 (ff_n40C_5v50) | +7.969616 (ss_125C_1v62) | +0.038904 (ff_n40C_5v50) |

### Extracted LUT and BEL register paths at 1.62 V

| Corner | Path group | Clock-to-Q and combinational delays (ns) | Setup time (ns) | Slack (ns) |
| --- | --- | --- | --- | --- |
| ss_125C_1v62 | lut-level1 | dffq_2 8.88 -> mux4_2 8.13 | 4.051 | -1.056406 |
| ss_125C_1v62 | lut-level2 | dffq_2 7.22 -> mux4_2 7.20 -> clkinv_2 1.42 -> aoi211_1 1.12 | 3.767 | -0.723977 |
| ss_125C_1v62 | bel-ce | dffq_1 7.17 -> nor2_1 1.35 -> aoi211_1 4.55 | 4.063 | +2.867949 |
| ss_125C_1v62 | bel-sr | dffq_1 5.27 -> aoi211_1 4.66 | 4.063 | +6.012415 |
| ss_125C_1v62 | bel-feedback | dffq_2 7.49 -> buf_8 2.27 -> nor2_1 1.02 -> aoi211_1 4.36 | 4.024 | +0.836479 |
| ss_n40C_1v62 | lut-level1 | dffq_2 8.30 -> mux4_2 8.58 | 3.660 | -0.545089 |
| ss_n40C_1v62 | lut-level2 | dffq_2 6.74 -> mux4_2 7.53 -> clkinv_2 1.26 -> aoi211_1 0.92 | 3.442 | +0.112440 |
| ss_n40C_1v62 | bel-ce | dffq_1 6.72 -> nor2_1 1.27 -> aoi211_1 3.96 | 3.917 | +4.125287 |
| ss_n40C_1v62 | bel-sr | dffq_1 4.84 -> aoi211_1 3.99 | 3.917 | +7.252209 |
| ss_n40C_1v62 | bel-feedback | dffq_2 6.97 -> buf_8 2.18 -> nor2_1 1.01 -> aoi211_1 3.77 | 3.859 | +2.205729 |

## 9t-228x28

[P&R request](requests/par-9t-228x28.request.json) · [Route](reports/9t-228x28/par.json) · [LEF STA](reports/9t-228x28/sta-lef-only.report.json) · [SPEF STA](reports/9t-228x28/sta-spef.report.json) · [Stage paths](reports/9t-228x28/anatomy)

Core 18018.20 µm², die 20998.70 µm², utilization 85.37%. Route DRC, antenna violations and unrouted nets are all zero. The routed netlist has 0 delay cells.

OpenROAD skipped `LEF58_EOLENCLOSURE` on Via1, Via2, Via3, Via4.

All 508 design nets carry extracted capacitance, all 193 pins match the SPEF ports, and every corner has zero reader warnings. Floating clock-load outputs are `clkload0/ZN`, `clkload1/ZN`, `clkload2/ZN`, `clkload3/ZN`, `clkload4/ZN`, `clkload5/ZN`, `clkload6/ZN`.

**LEF closure** — 15/15 corners pass setup and hold.

**SPEF closure** — 13/15 corners pass setup and hold.

Each slack is followed by its violating endpoint count in parentheses.

| Corner | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| ff_125C_1v98 | +15.73910 (0) | +0.09928 (0) | +15.12590 (0) | +0.11943 (0) |
| ff_125C_3v60 | +17.80380 (0) | +0.05737 (0) | +17.53840 (0) | +0.06940 (0) |
| ff_125C_5v50 | +18.41490 (0) | +0.04460 (0) | +18.18080 (0) | +0.05447 (0) |
| ff_n40C_1v98 | +16.83100 (0) | +0.06668 (0) | +16.27960 (0) | +0.08127 (0) |
| ff_n40C_3v60 | +18.52510 (0) | +0.03682 (0) | +18.26430 (0) | +0.04529 (0) |
| ff_n40C_5v50 | +18.90160 (0) | +0.02831 (0) | +18.71790 (0) | +0.03515 (0) |
| ss_125C_1v62 | +2.09092 (0) | +0.30009 (0) | -0.55363 (9) | +0.36006 (0) |
| ss_125C_3v00 | +14.76090 (0) | +0.11928 (0) | +14.00330 (0) | +0.14349 (0) |
| ss_125C_4v50 | +16.72690 (0) | +0.08275 (0) | +16.30150 (0) | +0.09962 (0) |
| ss_n40C_1v62 | +2.65163 (0) | +0.22773 (0) | -0.06604 (2) | +0.27730 (0) |
| ss_n40C_3v00 | +16.37330 (0) | +0.07940 (0) | +15.76760 (0) | +0.09619 (0) |
| ss_n40C_4v50 | +17.79100 (0) | +0.05494 (0) | +17.41870 (0) | +0.06665 (0) |
| tt_025C_1v80 | +12.87060 (0) | +0.13006 (0) | +11.72840 (0) | +0.15831 (0) |
| tt_025C_3v30 | +17.40940 (0) | +0.06219 (0) | +16.99630 (0) | +0.07511 (0) |
| tt_025C_5v00 | +18.25600 (0) | +0.04536 (0) | +17.96990 (0) | +0.05533 (0) |

### Minimum slack per stage across 15 corners

| Stage | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| stage1-port | +7.753316 (ss_125C_1v62) | +0.261365 (ff_n40C_5v50) | +6.927279 (ss_125C_1v62) | +0.341969 (ff_n40C_5v50) |
| stage1-loop | no path | no path | no path | no path |
| lut-level1 | +2.090918 (ss_125C_1v62) | +0.712852 (ff_n40C_5v50) | -0.553628 (ss_125C_1v62) | +0.771689 (ff_n40C_5v50) |
| lut-cfg | +8.408647 (ss_125C_1v62) | +0.325412 (ff_n40C_5v50) | +7.421793 (ss_125C_1v62) | +0.350928 (ff_n40C_5v50) |
| mid-align | +13.596951 (ss_125C_1v62) | +0.282983 (ff_n40C_5v50) | +13.085993 (ss_125C_1v62) | +0.287762 (ff_n40C_5v50) |
| lut-level2 | +3.543105 (ss_125C_1v62) | +0.585646 (ff_n40C_5v50) | +1.657654 (ss_125C_1v62) | +0.640059 (ff_n40C_5v50) |
| bel-ce | +7.713147 (ss_125C_1v62) | +0.352837 (ff_n40C_5v50) | +6.006380 (ss_125C_1v62) | +0.382889 (ff_n40C_5v50) |
| bel-sr | +8.665999 (ss_125C_1v62) | +0.345458 (ff_n40C_5v50) | +7.138301 (ss_125C_1v62) | +0.378109 (ff_n40C_5v50) |
| bel-feedback | +4.353837 (ss_125C_1v62) | +0.519189 (ff_n40C_5v50) | +1.991764 (ss_125C_1v62) | +0.597731 (ff_n40C_5v50) |
| output | +4.611490 (ss_125C_1v62) | +0.708460 (ff_n40C_5v50) | +3.448319 (ss_125C_1v62) | +0.820457 (ff_n40C_5v50) |
| track-hop | +11.159266 (ss_125C_1v62) | +0.028310 (ff_n40C_5v50) | +10.511510 (ss_125C_1v62) | +0.035151 (ff_n40C_5v50) |

### Extracted LUT and BEL register paths at 1.62 V

| Corner | Path group | Clock-to-Q and combinational delays (ns) | Setup time (ns) | Slack (ns) |
| --- | --- | --- | --- | --- |
| ss_125C_1v62 | lut-level1 | dffq_1 7.92 -> mux4_1 8.41 -> buf_1 2.37 | 1.855 | -0.553628 |
| ss_125C_1v62 | lut-level2 | dffq_1 4.99 -> mux4_1 5.31 -> clkinv_1 1.00 -> aoi211_1 3.58 | 3.468 | +1.657654 |
| ss_125C_1v62 | bel-ce | dffq_1 4.95 -> nor2_1 1.12 -> aoi211_1 4.46 | 3.468 | +6.006380 |
| ss_125C_1v62 | bel-sr | dffq_1 4.76 -> aoi211_1 4.63 | 3.468 | +7.138301 |
| ss_125C_1v62 | bel-feedback | dffq_2 5.41 -> buf_4 2.00 -> buf_1 1.83 -> nor2_1 0.85 -> aoi211_1 4.46 | 3.468 | +1.991764 |
| ss_n40C_1v62 | lut-level1 | dffq_1 7.49 -> mux4_1 8.74 -> buf_1 2.14 | 1.697 | -0.066041 |
| ss_n40C_1v62 | lut-level2 | dffq_1 4.53 -> mux4_1 4.84 -> clkinv_1 0.90 -> aoi211_1 3.32 | 3.295 | +3.108418 |
| ss_n40C_1v62 | bel-ce | dffq_1 4.55 -> nor2_1 1.06 -> aoi211_1 3.88 | 3.295 | +7.211301 |
| ss_n40C_1v62 | bel-sr | dffq_1 4.35 -> aoi211_1 3.99 | 3.295 | +8.364799 |
| ss_n40C_1v62 | bel-feedback | dffq_2 5.02 -> buf_4 1.94 -> buf_1 1.74 -> nor2_1 0.81 -> aoi211_1 3.88 | 3.295 | +3.310722 |

## 9t-388-hold025

[P&R request](requests/par-9t-388-hold025.request.json) · [Route](reports/9t-388-hold025/par.json) · [LEF STA](reports/9t-388-hold025/sta-lef-only.report.json) · [SPEF STA](reports/9t-388-hold025/sta-spef.report.json) · [Stage paths](reports/9t-388-hold025/anatomy)

Core 18018.20 µm², die 20998.70 µm², utilization 86.12%. Route DRC, antenna violations and unrouted nets are all zero. The routed netlist has 0 delay cells.

OpenROAD skipped `LEF58_EOLENCLOSURE` on Via1, Via2, Via3, Via4.

All 516 design nets carry extracted capacitance, all 193 pins match the SPEF ports, and every corner has zero reader warnings. Floating clock-load outputs are `clkload0/ZN`, `clkload1/ZN`, `clkload2/ZN`, `clkload3/ZN`, `clkload4/ZN`, `clkload5/ZN`, `clkload6/ZN`.

**LEF closure** — 15/15 corners pass setup and hold.

**SPEF closure** — 13/15 corners pass setup and hold.

Each slack is followed by its violating endpoint count in parentheses.

| Corner | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| ff_125C_1v98 | +15.73910 (0) | +0.09928 (0) | +15.13890 (0) | +0.11889 (0) |
| ff_125C_3v60 | +17.80380 (0) | +0.05737 (0) | +17.54770 (0) | +0.06908 (0) |
| ff_125C_5v50 | +18.41490 (0) | +0.04460 (0) | +18.18620 (0) | +0.05420 (0) |
| ff_n40C_1v98 | +16.83100 (0) | +0.06668 (0) | +16.28880 (0) | +0.08088 (0) |
| ff_n40C_3v60 | +18.52510 (0) | +0.03682 (0) | +18.27080 (0) | +0.04506 (0) |
| ff_n40C_5v50 | +18.90160 (0) | +0.02831 (0) | +18.72300 (0) | +0.03497 (0) |
| ss_125C_1v62 | +2.09092 (0) | +0.30009 (0) | -0.53884 (10) | +0.35844 (0) |
| ss_125C_3v00 | +14.76090 (0) | +0.11928 (0) | +14.02390 (0) | +0.14283 (0) |
| ss_125C_4v50 | +16.72690 (0) | +0.08275 (0) | +16.31480 (0) | +0.09917 (0) |
| ss_n40C_1v62 | +2.65163 (0) | +0.22773 (0) | -0.05386 (1) | +0.27595 (0) |
| ss_n40C_3v00 | +16.37330 (0) | +0.07940 (0) | +15.77960 (0) | +0.09574 (0) |
| ss_n40C_4v50 | +17.79100 (0) | +0.05494 (0) | +17.42820 (0) | +0.06634 (0) |
| tt_025C_1v80 | +12.87060 (0) | +0.13006 (0) | +11.73620 (0) | +0.15755 (0) |
| tt_025C_3v30 | +17.40940 (0) | +0.06219 (0) | +17.00760 (0) | +0.07476 (0) |
| tt_025C_5v00 | +18.25600 (0) | +0.04536 (0) | +17.97750 (0) | +0.05506 (0) |

### Minimum slack per stage across 15 corners

| Stage | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| stage1-port | +6.031643 (ss_125C_1v62) | +0.261365 (ff_n40C_5v50) | +5.205271 (ss_125C_1v62) | +0.340953 (ff_n40C_5v50) |
| stage1-loop | no path | no path | no path | no path |
| lut-level1 | +2.090918 (ss_125C_1v62) | +0.712852 (ff_n40C_5v50) | -0.538840 (ss_125C_1v62) | +0.775191 (ff_n40C_5v50) |
| lut-cfg | +8.408647 (ss_125C_1v62) | +0.325412 (ff_n40C_5v50) | +7.508093 (ss_125C_1v62) | +0.349735 (ff_n40C_5v50) |
| mid-align | +13.596951 (ss_125C_1v62) | +0.282983 (ff_n40C_5v50) | +13.035639 (ss_125C_1v62) | +0.288487 (ff_n40C_5v50) |
| lut-level2 | +3.543105 (ss_125C_1v62) | +0.585646 (ff_n40C_5v50) | +1.803626 (ss_125C_1v62) | +0.640116 (ff_n40C_5v50) |
| bel-ce | +7.713147 (ss_125C_1v62) | +0.352837 (ff_n40C_5v50) | +6.659214 (ss_125C_1v62) | +0.382975 (ff_n40C_5v50) |
| bel-sr | +8.665999 (ss_125C_1v62) | +0.345458 (ff_n40C_5v50) | +7.831830 (ss_125C_1v62) | +0.380364 (ff_n40C_5v50) |
| bel-feedback | +4.353837 (ss_125C_1v62) | +0.519189 (ff_n40C_5v50) | +2.572258 (ss_125C_1v62) | +0.579030 (ff_n40C_5v50) |
| output | +4.611490 (ss_125C_1v62) | +0.708460 (ff_n40C_5v50) | +3.567250 (ss_125C_1v62) | +0.814713 (ff_n40C_5v50) |
| track-hop | +11.159266 (ss_125C_1v62) | +0.028310 (ff_n40C_5v50) | +10.382339 (ss_125C_1v62) | +0.034965 (ff_n40C_5v50) |

### Extracted LUT and BEL register paths at 1.62 V

| Corner | Path group | Clock-to-Q and combinational delays (ns) | Setup time (ns) | Slack (ns) |
| --- | --- | --- | --- | --- |
| ss_125C_1v62 | lut-level1 | dffq_1 8.01 -> mux4_1 8.42 -> buf_1 2.28 | 1.831 | -0.538840 |
| ss_125C_1v62 | lut-level2 | dffq_1 5.04 -> mux4_1 5.64 -> clkinv_1 1.09 -> aoi211_1 3.14 | 3.280 | +1.803626 |
| ss_125C_1v62 | bel-ce | dffq_1 4.93 -> nor2_1 1.11 -> aoi211_1 4.01 | 3.286 | +6.659214 |
| ss_125C_1v62 | bel-sr | dffq_1 4.71 -> aoi211_1 4.17 | 3.286 | +7.831830 |
| ss_125C_1v62 | bel-feedback | dffq_2 5.45 -> buf_4 2.02 -> buf_1 1.82 -> nor2_1 0.84 -> aoi211_1 4.01 | 3.286 | +2.572258 |
| ss_n40C_1v62 | lut-level1 | dffq_1 7.48 -> mux4_1 8.78 -> buf_1 2.11 | 1.678 | -0.053857 |
| ss_n40C_1v62 | lut-level2 | dffq_1 4.57 -> mux4_1 5.15 -> clkinv_1 1.04 -> aoi211_1 2.90 | 3.037 | +3.297673 |
| ss_n40C_1v62 | bel-ce | dffq_1 4.54 -> nor2_1 1.04 -> aoi211_1 3.45 | 3.046 | +7.917858 |
| ss_n40C_1v62 | bel-sr | dffq_1 4.31 -> aoi211_1 3.54 | 3.046 | +9.100808 |
| ss_n40C_1v62 | bel-feedback | dffq_2 5.06 -> buf_4 1.97 -> buf_1 1.74 -> nor2_1 0.80 -> aoi211_1 3.45 | 3.046 | +3.937461 |

## 9t-388-nobuf1

[P&R request](requests/par-9t-388-nobuf1.request.json) · [Route](reports/9t-388-nobuf1/par.json) · [LEF STA](reports/9t-388-nobuf1/sta-lef-only.report.json) · [SPEF STA](reports/9t-388-nobuf1/sta-spef.report.json) · [Stage paths](reports/9t-388-nobuf1/anatomy)

Core 18018.20 µm², die 20998.70 µm², utilization 84.15%. Route DRC, antenna violations and unrouted nets are all zero. The routed netlist has 0 delay cells.

OpenROAD skipped `LEF58_EOLENCLOSURE` on Via1, Via2, Via3, Via4.

All 503 design nets carry extracted capacitance, all 193 pins match the SPEF ports, and every corner has zero reader warnings. Floating clock-load outputs are `clkload0/ZN`, `clkload1/ZN`, `clkload2/ZN`, `clkload3/ZN`, `clkload4/ZN`, `clkload5/ZN`.

**LEF closure** — 15/15 corners pass setup and hold.

**SPEF closure** — 13/15 corners pass setup and hold.

Each slack is followed by its violating endpoint count in parentheses.

| Corner | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| ff_125C_1v98 | +15.73910 (0) | +0.09928 (0) | +15.13500 (0) | +0.11873 (0) |
| ff_125C_3v60 | +17.80380 (0) | +0.05737 (0) | +17.54750 (0) | +0.06898 (0) |
| ff_125C_5v50 | +18.39850 (0) | +0.04460 (0) | +18.17110 (0) | +0.05412 (0) |
| ff_n40C_1v98 | +16.83530 (0) | +0.06668 (0) | +16.28310 (0) | +0.08076 (0) |
| ff_n40C_3v60 | +18.51200 (0) | +0.03682 (0) | +18.26910 (0) | +0.04500 (0) |
| ff_n40C_5v50 | +18.88860 (0) | +0.02831 (0) | +18.72190 (0) | +0.03491 (0) |
| ss_125C_1v62 | +2.15275 (0) | +0.30009 (0) | -0.52159 (7) | +0.35796 (0) |
| ss_125C_3v00 | +14.76090 (0) | +0.11928 (0) | +14.01600 (0) | +0.14264 (0) |
| ss_125C_4v50 | +16.72510 (0) | +0.08275 (0) | +16.30920 (0) | +0.09903 (0) |
| ss_n40C_1v62 | +2.73346 (0) | +0.22773 (0) | -0.00345 (1) | +0.27555 (0) |
| ss_n40C_3v00 | +16.37680 (0) | +0.07940 (0) | +15.76640 (0) | +0.09560 (0) |
| ss_n40C_4v50 | +17.75550 (0) | +0.05494 (0) | +17.42300 (0) | +0.06624 (0) |
| tt_025C_1v80 | +12.88770 (0) | +0.13006 (0) | +11.73660 (0) | +0.15732 (0) |
| tt_025C_3v30 | +17.40940 (0) | +0.06219 (0) | +17.00460 (0) | +0.07465 (0) |
| tt_025C_5v00 | +18.23330 (0) | +0.04536 (0) | +17.97420 (0) | +0.05498 (0) |

### Minimum slack per stage across 15 corners

| Stage | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| stage1-port | +9.887220 (ss_125C_1v62) | +0.261360 (ff_n40C_5v50) | +9.075017 (ss_125C_1v62) | +0.337632 (ff_n40C_5v50) |
| stage1-loop | no path | no path | no path | no path |
| lut-level1 | +2.152747 (ss_125C_1v62) | +0.713614 (ff_n40C_5v50) | -0.521590 (ss_125C_1v62) | +0.787081 (ff_n40C_5v50) |
| lut-cfg | +8.475065 (ss_125C_1v62) | +0.325753 (ff_n40C_5v50) | +7.453617 (ss_125C_1v62) | +0.352268 (ff_n40C_5v50) |
| mid-align | +13.596951 (ss_125C_1v62) | +0.282983 (ff_n40C_5v50) | +13.121742 (ss_125C_1v62) | +0.287941 (ff_n40C_5v50) |
| lut-level2 | +3.543070 (ss_125C_1v62) | +0.585646 (ff_n40C_5v50) | +1.960047 (ss_125C_1v62) | +0.639414 (ff_n40C_5v50) |
| bel-ce | +7.713147 (ss_125C_1v62) | +0.352837 (ff_n40C_5v50) | +6.767108 (ss_125C_1v62) | +0.380923 (ff_n40C_5v50) |
| bel-sr | +8.665964 (ss_125C_1v62) | +0.345458 (ff_n40C_5v50) | +8.000356 (ss_125C_1v62) | +0.370316 (ff_n40C_5v50) |
| bel-feedback | +5.472887 (ss_125C_1v62) | +0.528633 (ff_n40C_5v50) | +3.866091 (ss_125C_1v62) | +0.579033 (ff_n40C_5v50) |
| output | +4.391263 (ss_125C_1v62) | +0.719607 (ff_n40C_5v50) | +3.254650 (ss_125C_1v62) | +0.821597 (ff_n40C_5v50) |
| track-hop | +10.759571 (ss_125C_1v62) | +0.028310 (ff_n40C_5v50) | +9.508793 (ss_125C_1v62) | +0.034911 (ff_n40C_5v50) |

### Extracted LUT and BEL register paths at 1.62 V

| Corner | Path group | Clock-to-Q and combinational delays (ns) | Setup time (ns) | Slack (ns) |
| --- | --- | --- | --- | --- |
| ss_125C_1v62 | lut-level1 | dffq_1 8.00 -> mux4_1 8.39 -> clkbuf_1 2.27 | 1.870 | -0.521590 |
| ss_125C_1v62 | lut-level2 | dffq_1 5.01 -> mux4_1 5.56 -> clkinv_1 1.12 -> aoi211_1 3.09 | 3.257 | +1.960047 |
| ss_125C_1v62 | bel-ce | dffq_1 4.87 -> nor2_1 1.03 -> aoi211_1 4.09 | 3.240 | +6.767108 |
| ss_125C_1v62 | bel-sr | dffq_1 4.66 -> aoi211_1 4.08 | 3.257 | +8.000356 |
| ss_125C_1v62 | bel-feedback | dffq_2 5.90 -> buf_4 2.36 -> nor2_1 0.94 -> aoi211_1 3.75 | 3.184 | +3.866091 |
| ss_n40C_1v62 | lut-level1 | dffq_1 7.47 -> mux4_1 8.76 -> clkbuf_1 2.07 | 1.711 | -0.003451 |
| ss_n40C_1v62 | lut-level2 | dffq_1 4.55 -> mux4_1 5.07 -> clkinv_1 1.05 -> aoi211_1 2.85 | 3.006 | +3.471126 |
| ss_n40C_1v62 | bel-ce | dffq_1 4.53 -> nor2_1 1.02 -> aoi211_1 3.63 | 2.943 | +7.869361 |
| ss_n40C_1v62 | bel-sr | dffq_1 4.29 -> aoi211_1 3.64 | 2.943 | +9.125137 |
| ss_n40C_1v62 | bel-feedback | dffq_2 5.49 -> buf_4 2.38 -> nor2_1 0.92 -> aoi211_1 3.20 | 2.907 | +5.104998 |

## 9t-388-launch2

[P&R request](requests/par-9t-388-launch2.request.json) · [Route](reports/9t-388-launch2/par.json) · [LEF STA](reports/9t-388-launch2/sta-lef-only.report.json) · [SPEF STA](reports/9t-388-launch2/sta-spef.report.json) · [Stage paths](reports/9t-388-launch2/anatomy)

Core 18018.20 µm², die 20998.70 µm², utilization 84.85%. Route DRC, antenna violations and unrouted nets are all zero. The routed netlist has 0 delay cells.

OpenROAD skipped `LEF58_EOLENCLOSURE` on Via1, Via2, Via3, Via4.

All 504 design nets carry extracted capacitance, all 193 pins match the SPEF ports, and every corner has zero reader warnings. Floating clock-load outputs are `clkload0/ZN`, `clkload1/ZN`, `clkload2/ZN`, `clkload3/ZN`, `clkload4/ZN`, `clkload5/ZN`, `clkload6/ZN`.

**LEF closure** — 15/15 corners pass setup and hold.

**SPEF closure** — 15/15 corners pass setup and hold.

Each slack is followed by its violating endpoint count in parentheses.

| Corner | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| ff_125C_1v98 | +15.73910 (0) | +0.09928 (0) | +15.38650 (0) | +0.11392 (0) |
| ff_125C_3v60 | +17.80380 (0) | +0.05737 (0) | +17.62490 (0) | +0.06611 (0) |
| ff_125C_5v50 | +18.41490 (0) | +0.04460 (0) | +18.27250 (0) | +0.05176 (0) |
| ff_n40C_1v98 | +16.89240 (0) | +0.06668 (0) | +16.62150 (0) | +0.07728 (0) |
| ff_n40C_3v60 | +18.52510 (0) | +0.03682 (0) | +18.40160 (0) | +0.04297 (0) |
| ff_n40C_5v50 | +18.91130 (0) | +0.02831 (0) | +18.81680 (0) | +0.03328 (0) |
| ss_125C_1v62 | +3.54305 (0) | +0.30009 (0) | +1.94974 (0) | +0.34364 (0) |
| ss_125C_3v00 | +14.76090 (0) | +0.11928 (0) | +14.35250 (0) | +0.13686 (0) |
| ss_125C_4v50 | +16.72690 (0) | +0.08275 (0) | +16.46430 (0) | +0.09500 (0) |
| ss_n40C_1v62 | +4.43501 (0) | +0.22773 (0) | +2.57477 (0) | +0.26371 (0) |
| ss_n40C_3v00 | +16.43930 (0) | +0.07940 (0) | +16.13640 (0) | +0.09159 (0) |
| ss_n40C_4v50 | +17.80960 (0) | +0.05494 (0) | +17.62600 (0) | +0.06344 (0) |
| tt_025C_1v80 | +13.29930 (0) | +0.13006 (0) | +12.71450 (0) | +0.15057 (0) |
| tt_025C_3v30 | +17.40940 (0) | +0.06219 (0) | +17.19340 (0) | +0.07157 (0) |
| tt_025C_5v00 | +18.25840 (0) | +0.04536 (0) | +18.10990 (0) | +0.05260 (0) |

### Minimum slack per stage across 15 corners

| Stage | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| stage1-port | +9.825156 (ss_125C_1v62) | +0.261365 (ff_n40C_5v50) | +8.955806 (ss_125C_1v62) | +0.337586 (ff_n40C_5v50) |
| stage1-loop | no path | no path | no path | no path |
| lut-level1 | +3.879463 (ss_125C_1v62) | +0.636217 (ff_n40C_5v50) | +1.949738 (ss_125C_1v62) | +0.695160 (ff_n40C_5v50) |
| lut-cfg | +8.408647 (ss_125C_1v62) | +0.325283 (ff_n40C_5v50) | +7.450133 (ss_125C_1v62) | +0.350070 (ff_n40C_5v50) |
| mid-align | +13.596951 (ss_125C_1v62) | +0.282983 (ff_n40C_5v50) | +12.715465 (ss_125C_1v62) | +0.289703 (ff_n40C_5v50) |
| lut-level2 | +3.543045 (ss_125C_1v62) | +0.585646 (ff_n40C_5v50) | +2.144326 (ss_125C_1v62) | +0.642238 (ff_n40C_5v50) |
| bel-ce | +7.713147 (ss_125C_1v62) | +0.352837 (ff_n40C_5v50) | +6.263062 (ss_125C_1v62) | +0.384468 (ff_n40C_5v50) |
| bel-sr | +8.665939 (ss_125C_1v62) | +0.345458 (ff_n40C_5v50) | +7.772780 (ss_125C_1v62) | +0.371506 (ff_n40C_5v50) |
| bel-feedback | +4.467053 (ss_125C_1v62) | +0.536120 (ff_n40C_5v50) | +2.883839 (ss_125C_1v62) | +0.630138 (ff_n40C_5v50) |
| output | +4.717577 (ss_125C_1v62) | +0.728324 (ff_n40C_5v50) | +3.786081 (ss_125C_1v62) | +0.818723 (ff_n40C_5v50) |
| track-hop | +10.759571 (ss_125C_1v62) | +0.028310 (ff_n40C_5v50) | +9.860662 (ss_125C_1v62) | +0.033277 (ff_n40C_5v50) |

### Extracted LUT and BEL register paths at 1.62 V

| Corner | Path group | Clock-to-Q and combinational delays (ns) | Setup time (ns) | Slack (ns) |
| --- | --- | --- | --- | --- |
| ss_125C_1v62 | lut-level1 | dffq_2 6.44 -> mux4_1 7.38 -> buf_1 2.38 | 1.863 | +1.949738 |
| ss_125C_1v62 | lut-level2 | dffq_1 5.01 -> mux4_1 5.35 -> clkinv_1 1.05 -> aoi211_1 3.16 | 3.288 | +2.144326 |
| ss_125C_1v62 | bel-ce | dffq_1 5.05 -> nor2_1 1.26 -> aoi211_1 4.13 | 3.301 | +6.263062 |
| ss_125C_1v62 | bel-sr | dffq_1 4.72 -> aoi211_1 4.21 | 3.301 | +7.772780 |
| ss_125C_1v62 | bel-feedback | dffq_2 5.31 -> buf_4 2.00 -> buf_1 1.87 -> nor2_1 0.87 -> aoi211_1 3.85 | 3.214 | +2.883839 |
| ss_n40C_1v62 | lut-level1 | dffq_2 6.01 -> mux4_1 7.52 -> buf_1 2.19 | 1.708 | +2.574772 |
| ss_n40C_1v62 | lut-level2 | dffq_1 4.55 -> mux4_1 4.88 -> clkinv_1 0.95 -> aoi211_1 2.92 | 3.050 | +3.656999 |
| ss_n40C_1v62 | bel-ce | dffq_1 4.65 -> nor2_1 1.19 -> aoi211_1 3.59 | 3.067 | +7.505163 |
| ss_n40C_1v62 | bel-sr | dffq_1 4.31 -> aoi211_1 3.58 | 3.067 | +9.038082 |
| ss_n40C_1v62 | bel-feedback | dffq_2 4.92 -> buf_4 1.92 -> buf_1 1.79 -> nor2_1 0.84 -> aoi211_1 3.30 | 2.948 | +4.275815 |

## 9t-388-setup2

[P&R request](requests/par-9t-388-setup2.request.json) · [Error report](reports/9t-388-setup2/par.json) · [CTS log](reports/9t-388-setup2/cts.txt)

Stopped at CTS before routing or STA. OpenROAD reported `[ERROR RSZ-0060] Max buffer count reached.`

## 9t-388-setup05

[P&R request](requests/par-9t-388-setup05.request.json) · [Route](reports/9t-388-setup05/par.json) · [LEF STA](reports/9t-388-setup05/sta-lef-only.report.json) · [SPEF STA](reports/9t-388-setup05/sta-spef.report.json) · [Stage paths](reports/9t-388-setup05/anatomy)

Core 18018.20 µm², die 20998.70 µm², utilization 86.31%. Route DRC, antenna violations and unrouted nets are all zero. The routed netlist has 0 delay cells.

OpenROAD skipped `LEF58_EOLENCLOSURE` on Via1, Via2, Via3, Via4.

All 518 design nets carry extracted capacitance, all 193 pins match the SPEF ports, and every corner has zero reader warnings. Floating clock-load outputs are `clkload0/ZN`, `clkload1/ZN`, `clkload2/ZN`, `clkload3/ZN`, `clkload4/ZN`, `clkload5/ZN`, `clkload6/ZN`.

**LEF closure** — 15/15 corners pass setup and hold.

**SPEF closure** — 14/15 corners pass setup and hold.

Each slack is followed by its violating endpoint count in parentheses.

| Corner | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| ff_125C_1v98 | +15.73910 (0) | +0.09928 (0) | +15.21250 (0) | +0.11899 (0) |
| ff_125C_3v60 | +17.80380 (0) | +0.05737 (0) | +17.58850 (0) | +0.06914 (0) |
| ff_125C_5v50 | +18.41490 (0) | +0.04460 (0) | +18.21200 (0) | +0.05425 (0) |
| ff_n40C_1v98 | +16.83100 (0) | +0.06668 (0) | +16.34430 (0) | +0.08095 (0) |
| ff_n40C_3v60 | +18.52510 (0) | +0.03682 (0) | +18.29890 (0) | +0.04511 (0) |
| ff_n40C_5v50 | +18.90160 (0) | +0.02831 (0) | +18.74720 (0) | +0.03500 (0) |
| ss_125C_1v62 | +2.09092 (0) | +0.30009 (0) | -0.26066 (7) | +0.35874 (0) |
| ss_125C_3v00 | +14.76090 (0) | +0.11928 (0) | +14.11190 (0) | +0.14295 (0) |
| ss_125C_4v50 | +16.72690 (0) | +0.08275 (0) | +16.37660 (0) | +0.09925 (0) |
| ss_n40C_1v62 | +2.65163 (0) | +0.22773 (0) | +0.24371 (0) | +0.27620 (0) |
| ss_n40C_3v00 | +16.37330 (0) | +0.07940 (0) | +15.84360 (0) | +0.09582 (0) |
| ss_n40C_4v50 | +17.79100 (0) | +0.05494 (0) | +17.47110 (0) | +0.06639 (0) |
| tt_025C_1v80 | +12.87060 (0) | +0.13006 (0) | +11.85570 (0) | +0.15769 (0) |
| tt_025C_3v30 | +17.40940 (0) | +0.06219 (0) | +17.05610 (0) | +0.07482 (0) |
| tt_025C_5v00 | +18.25600 (0) | +0.04536 (0) | +18.01310 (0) | +0.05511 (0) |

### Minimum slack per stage across 15 corners

| Stage | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| stage1-port | +7.753316 (ss_125C_1v62) | +0.261365 (ff_n40C_5v50) | +6.948075 (ss_125C_1v62) | +0.340704 (ff_n40C_5v50) |
| stage1-loop | no path | no path | no path | no path |
| lut-level1 | +2.090918 (ss_125C_1v62) | +0.580400 (ff_n40C_5v50) | -0.260659 (ss_125C_1v62) | +0.678638 (ff_n40C_5v50) |
| lut-cfg | +8.408647 (ss_125C_1v62) | +0.318919 (ff_n40C_5v50) | +7.600855 (ss_125C_1v62) | +0.354903 (ff_n40C_5v50) |
| mid-align | +13.596951 (ss_125C_1v62) | +0.282983 (ff_n40C_5v50) | +13.068333 (ss_125C_1v62) | +0.287762 (ff_n40C_5v50) |
| lut-level2 | +3.543105 (ss_125C_1v62) | +0.585646 (ff_n40C_5v50) | +2.134407 (ss_125C_1v62) | +0.640031 (ff_n40C_5v50) |
| bel-ce | +7.713147 (ss_125C_1v62) | +0.352837 (ff_n40C_5v50) | +6.685008 (ss_125C_1v62) | +0.379457 (ff_n40C_5v50) |
| bel-sr | +8.665999 (ss_125C_1v62) | +0.345458 (ff_n40C_5v50) | +7.844300 (ss_125C_1v62) | +0.368036 (ff_n40C_5v50) |
| bel-feedback | +4.353837 (ss_125C_1v62) | +0.519189 (ff_n40C_5v50) | +2.896741 (ss_125C_1v62) | +0.592014 (ff_n40C_5v50) |
| output | +4.611490 (ss_125C_1v62) | +0.708460 (ff_n40C_5v50) | +3.621830 (ss_125C_1v62) | +0.806683 (ff_n40C_5v50) |
| track-hop | +11.159266 (ss_125C_1v62) | +0.028310 (ff_n40C_5v50) | +10.402644 (ss_125C_1v62) | +0.034999 (ff_n40C_5v50) |

### Extracted LUT and BEL register paths at 1.62 V

| Corner | Path group | Clock-to-Q and combinational delays (ns) | Setup time (ns) | Slack (ns) |
| --- | --- | --- | --- | --- |
| ss_125C_1v62 | lut-level1 | dffq_1 7.86 -> mux4_1 8.32 -> buf_1 2.26 | 1.828 | -0.260659 |
| ss_125C_1v62 | lut-level2 | dffq_1 4.99 -> mux4_1 5.41 -> clkinv_1 1.12 -> aoi211_1 3.09 | 3.252 | +2.134407 |
| ss_125C_1v62 | bel-ce | dffq_1 4.87 -> nor2_1 1.03 -> aoi211_1 4.15 | 3.265 | +6.685008 |
| ss_125C_1v62 | bel-sr | dffq_1 4.75 -> aoi211_1 4.14 | 3.265 | +7.844300 |
| ss_125C_1v62 | bel-feedback | dffq_2 5.36 -> buf_4 1.98 -> buf_1 1.79 -> nor2_1 0.80 -> aoi211_1 3.92 | 3.252 | +2.896741 |
| ss_n40C_1v62 | lut-level1 | dffq_1 7.32 -> mux4_1 8.66 -> buf_1 2.10 | 1.674 | +0.243709 |
| ss_n40C_1v62 | lut-level2 | dffq_1 4.53 -> mux4_1 4.93 -> clkinv_1 1.03 -> aoi211_1 2.85 | 2.999 | +3.654666 |
| ss_n40C_1v62 | bel-ce | dffq_1 4.48 -> nor2_1 0.97 -> aoi211_1 3.61 | 3.018 | +7.928768 |
| ss_n40C_1v62 | bel-sr | dffq_1 4.34 -> aoi211_1 3.51 | 3.018 | +9.128843 |
| ss_n40C_1v62 | bel-feedback | dffq_2 4.97 -> buf_4 1.91 -> buf_1 1.71 -> nor2_1 0.76 -> aoi211_1 3.36 | 2.999 | +4.285779 |
