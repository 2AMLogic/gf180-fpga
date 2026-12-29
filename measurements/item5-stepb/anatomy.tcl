# The DEF retains the synthesized module instances and Q net names. Sort
# every flop into a register bank so missing or renamed boundaries fail.
set input_ffs {}
set output_ffs {}
foreach bank {partial select ce rst} { set mid($bank) {} }
foreach ff [get_cells -hierarchical -filter {ref_name =~ *dff*}] {
    set instance [get_full_name $ff]
    if {[string match *.u_output/* $instance]} {
        lappend output_ffs $ff
    } elseif {[string match *.u_mid/* $instance]} {
        set q [get_pins -of_objects $ff -filter {full_name =~ */Q}]
        set net [get_full_name [get_nets -of_objects $q]]
        if {![regexp {\.(partial|select|ce|rst)_q} $net -> bank]} {
            error "Unknown middle register $instance on net $net"
        }
        lappend mid($bank) $ff
    } else {
        lappend input_ffs $ff
    }
}
foreach {bank count} {partial 16 select 8 ce 4 rst 4} {
    if {[llength $mid($bank)] != $count} { error "Expected $count middle $bank flops" }
}
if {[llength $output_ffs] != 4 || ![llength $input_ffs]} { error "Missing tile registers" }
proc dpins {ffs} { get_pins -of_objects $ffs -filter {full_name =~ */D} }
set input_d [dpins $input_ffs]
set partial_d [dpins $mid(partial)]
set output_d [dpins $output_ffs]
puts "KLT_STAGES input [llength $input_ffs] partial 16 select 8 ce 4 rst 4 output 4"
klt_stage stage1-port -from $inputs_noclk -to $input_d
klt_stage stage1-loop -from $output_ffs -to $input_d
klt_stage lut-level1 -from $input_ffs -to $partial_d
klt_stage lut-cfg -from $inputs_noclk -to $partial_d
klt_stage mid-align -from $input_ffs -to [dpins [concat $mid(select) $mid(ce) $mid(rst)]]
klt_stage lut-level2 -from [concat $mid(partial) $mid(select)] -to $output_d
klt_stage bel-ce -from $mid(ce) -to $output_d
klt_stage bel-sr -from $mid(rst) -to $output_d
klt_stage bel-feedback -from $output_ffs -to $output_d
klt_stage output -from $output_ffs -to [all_outputs]
klt_stage track-hop -from $inputs_noclk -to [all_outputs]
puts "KLT_STAGES_END"
