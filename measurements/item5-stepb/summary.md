# ADR-0007 timing measurements for issue #380

Setup and hold slacks are in ns. All four routes use the 20 ns ideal clock, zero input and output delays, and the 15 pre-registered corners. All configuration ports are timed.

## 9t-380-control

[P&R request](../item5-stepa/requests/par-9t-380-control.request.json) · [Route](../item5-stepa/reports/9t-380-control/par.json) · [LEF STA](../item5-stepa/reports/9t-380-control/sta-lef-only.report.json) · [SPEF STA](../item5-stepa/reports/9t-380-control/sta-spef.report.json) · [Stage paths](../item5-stepa/reports/9t-380-control/anatomy)

Core 14464.80 µm², die 17146.10 µm², utilization 83.32%. Route DRC, antenna violations and unrouted nets are all zero. The routed netlist has 20 delay cells.

All 445 design nets carry extracted capacitance, all 193 pins match the SPEF ports, and every corner has zero reader warnings. Floating clock-load outputs are `clkload0/ZN`.

**Step B gate unmet.** `stage1-port` 20 violating endpoint(s) at `ss_125C_1v62` (lef) · `stage1-port` 20 violating endpoint(s) at `ss_125C_1v62` (spef) · `stage1-port` 20 violating endpoint(s) at `ss_n40C_1v62` (spef)

| Corner | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| ff_125C_1v98 | +14.36310 | +0.09928 | +13.84340 | +0.12003 |
| ff_125C_3v60 | +17.12730 | +0.05737 | +16.85220 | +0.06976 |
| ff_125C_5v50 | +17.91600 | +0.04460 | +17.72830 | +0.05476 |
| ff_n40C_1v98 | +15.97860 | +0.06668 | +15.54970 | +0.08171 |
| ff_n40C_3v60 | +18.09330 | +0.03682 | +17.90240 | +0.04554 |
| ff_n40C_5v50 | +18.59390 | +0.02831 | +18.45590 | +0.03535 |
| ss_125C_1v62 | -1.19700 | +0.30009 | -3.48647 | +0.36183 |
| ss_125C_3v00 | +13.24460 | +0.11928 | +12.59090 | +0.14420 |
| ss_125C_4v50 | +15.77540 | +0.08275 | +15.37900 | +0.10012 |
| ss_n40C_1v62 | +0.22732 | +0.22773 | -1.20142 | +0.27877 |
| ss_n40C_3v00 | +15.47530 | +0.07940 | +15.01470 | +0.09669 |
| ss_n40C_4v50 | +17.20820 | +0.05494 | +16.92770 | +0.06700 |
| tt_025C_1v80 | +11.34260 | +0.13006 | +10.41210 | +0.15915 |
| tt_025C_3v30 | +16.65190 | +0.06219 | +16.31490 | +0.07549 |
| tt_025C_5v00 | +17.75190 | +0.04536 | +17.52840 | +0.05563 |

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

All 469 design nets carry extracted capacitance, all 193 pins match the SPEF ports, and every corner has zero reader warnings. Floating clock-load outputs are `clkload0/ZN`.

**Step B gate met.**

| Corner | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| ff_125C_1v98 | +14.41880 | +0.09928 | +13.95290 | +0.12346 |
| ff_125C_3v60 | +17.14630 | +0.05737 | +16.93970 | +0.07181 |
| ff_125C_5v50 | +17.94660 | +0.04460 | +17.79360 | +0.05644 |
| ff_n40C_1v98 | +16.01410 | +0.06668 | +15.66920 | +0.08419 |
| ff_n40C_3v60 | +18.10550 | +0.03682 | +17.96420 | +0.04699 |
| ff_n40C_5v50 | +18.60850 | +0.02831 | +18.50360 | +0.03652 |
| ss_125C_1v62 | -1.01990 | +0.30009 | -2.84567 | +0.37200 |
| ss_125C_3v00 | +13.29480 | +0.11928 | +12.78810 | +0.14832 |
| ss_125C_4v50 | +15.81290 | +0.08275 | +15.50570 | +0.10300 |
| ss_n40C_1v62 | +1.27638 | +0.22773 | -0.55595 | +0.28724 |
| ss_n40C_3v00 | +15.50810 | +0.07940 | +15.15970 | +0.09955 |
| ss_n40C_4v50 | +17.23330 | +0.05494 | +17.01880 | +0.06899 |
| tt_025C_1v80 | +11.42370 | +0.13006 | +10.67760 | +0.16393 |
| tt_025C_3v30 | +16.67800 | +0.06219 | +16.41630 | +0.07769 |
| tt_025C_5v00 | +17.77150 | +0.04536 | +17.59960 | +0.05732 |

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

All 431 design nets carry extracted capacitance, all 193 pins match the SPEF ports, and every corner has zero reader warnings. Floating clock-load outputs are `clkload0/ZN`, `clkload1/ZN`, `clkload2/ZN`, `clkload3/ZN`, `clkload4/ZN`, `clkload5/ZN`, `clkload6/ZN`.

**LEF closure** — 15/15 corners pass setup and hold.

**SPEF closure** — 13/15 corners pass setup and hold.

| Corner | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| ff_125C_1v98 | +15.32310 | +0.10711 | +14.97580 | +0.13126 |
| ff_125C_3v60 | +17.59420 | +0.06248 | +17.38740 | +0.07641 |
| ff_125C_5v50 | +18.28520 | +0.04891 | +18.08250 | +0.06013 |
| ff_n40C_1v98 | +16.50800 | +0.07248 | +16.22550 | +0.08966 |
| ff_n40C_3v60 | +18.35730 | +0.04028 | +18.19020 | +0.04996 |
| ff_n40C_5v50 | +18.80670 | +0.03117 | +18.64740 | +0.03890 |
| ss_125C_1v62 | +0.36987 | +0.33398 | -1.05641 | +0.40639 |
| ss_125C_3v00 | +13.96180 | +0.13445 | +13.56000 | +0.16321 |
| ss_125C_4v50 | +16.25650 | +0.09278 | +15.92510 | +0.11332 |
| ss_n40C_1v62 | +1.11405 | +0.25407 | -0.54509 | +0.31436 |
| ss_n40C_3v00 | +15.81780 | +0.08924 | +15.51170 | +0.10959 |
| ss_n40C_4v50 | +17.44910 | +0.06206 | +17.17530 | +0.07602 |
| tt_025C_1v80 | +12.37110 | +0.14372 | +11.72720 | +0.17669 |
| tt_025C_3v30 | +17.05980 | +0.06820 | +16.83650 | +0.08392 |
| tt_025C_5v00 | +18.04000 | +0.05038 | +17.82160 | +0.06204 |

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

All 508 design nets carry extracted capacitance, all 193 pins match the SPEF ports, and every corner has zero reader warnings. Floating clock-load outputs are `clkload0/ZN`, `clkload1/ZN`, `clkload2/ZN`, `clkload3/ZN`, `clkload4/ZN`, `clkload5/ZN`, `clkload6/ZN`.

**LEF closure** — 15/15 corners pass setup and hold.

**SPEF closure** — 13/15 corners pass setup and hold.

| Corner | LEF setup | LEF hold | SPEF setup | SPEF hold |
| --- | --- | --- | --- | --- |
| ff_125C_1v98 | +15.73910 | +0.09928 | +15.12590 | +0.11943 |
| ff_125C_3v60 | +17.80380 | +0.05737 | +17.53840 | +0.06940 |
| ff_125C_5v50 | +18.41490 | +0.04460 | +18.18080 | +0.05447 |
| ff_n40C_1v98 | +16.83100 | +0.06668 | +16.27960 | +0.08127 |
| ff_n40C_3v60 | +18.52510 | +0.03682 | +18.26430 | +0.04529 |
| ff_n40C_5v50 | +18.90160 | +0.02831 | +18.71790 | +0.03515 |
| ss_125C_1v62 | +2.09092 | +0.30009 | -0.55363 | +0.36006 |
| ss_125C_3v00 | +14.76090 | +0.11928 | +14.00330 | +0.14349 |
| ss_125C_4v50 | +16.72690 | +0.08275 | +16.30150 | +0.09962 |
| ss_n40C_1v62 | +2.65163 | +0.22773 | -0.06604 | +0.27730 |
| ss_n40C_3v00 | +16.37330 | +0.07940 | +15.76760 | +0.09619 |
| ss_n40C_4v50 | +17.79100 | +0.05494 | +17.41870 | +0.06665 |
| tt_025C_1v80 | +12.87060 | +0.13006 | +11.72840 | +0.15831 |
| tt_025C_3v30 | +17.40940 | +0.06219 | +16.99630 | +0.07511 |
| tt_025C_5v00 | +18.25600 | +0.04536 | +17.96990 | +0.05533 |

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
