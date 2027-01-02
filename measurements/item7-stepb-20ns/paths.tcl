# The paths localize.py compares, on the routed three-stage tile at
# ss_125C_1v62. localize.py prepends `set lib` (the PDK library directory) and
# `set clock_mode`. `ideal` is the clock of ../item7-stepb/sta.request.json;
# `propagated` adds the clock network delay that the SDF holds. Period, I/O
# delays, geometry and parasitics are the same in both.
set route measurements/item5-stepb
read_lef $lib/techlef/gf180mcu_fd_sc_mcu9t5v0__nom.tlef
read_lef $lib/lef/gf180mcu_fd_sc_mcu9t5v0.lef
read_def $route/work/9t-388-launch2/logic_tile_routed_3stage.def
read_liberty $lib/lib/gf180mcu_fd_sc_mcu9t5v0__ss_125C_1v62.lib
set_cmd_units -time ns -capacitance pF
create_clock -name clk -period 20.0 [get_ports clk]
if {$clock_mode eq "propagated"} { set_propagated_clock [get_clocks clk] }
set_input_delay 0.0 -clock clk [lsearch -inline -all -not -exact [all_inputs] [get_ports clk]]
set_output_delay 0.0 -clock clk [all_outputs]
read_spef $route/reports/9t-388-launch2/logic_tile_routed_3stage.spef

proc path {name args} {
    puts "PATH $name"
    report_checks -path_delay max -format full_clock_expanded -digits 3 {*}$args
    puts "ENDPATH"
}
path output -from [get_pins {g_slice[3].u_output/_8_/CLK}] -fall_to [get_ports {s_out[2]}]
path loop_out -from [get_pins {g_slice[2].u_output/_8_/CLK}] \
    -fall_through [get_pins {u_sm/_214_/ZN u_sm/_213_/Z}] -fall_to [get_ports {w_out[1]}]
path loop_in -from [get_ports {e_in[2]}] -fall_to [get_pins _02_/D]
path registers -from [all_registers -clock_pins] -to [all_registers -data_pins]
puts "PATH all_outputs"
report_checks -path_delay max -to [all_outputs] -group_path_count 200 \
    -endpoint_path_count 1 -format end -digits 3
puts "ENDPATH"
exit
