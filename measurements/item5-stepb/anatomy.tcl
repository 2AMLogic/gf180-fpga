# anatomy.tcl -- per-stage split of the worst setup path of the three-stage
# Step B tile at one corner, played under OpenROAD after the header of klt's
# own generated ss_125C_1v62 STA script (read_lef, read_def, read_liberty, the
# pre-registered clock and I/O delays; see measurements/item5-stepa/run.sh,
# `stages` phase, which builds both tiles). Appended once without the SPEF
# (LEF) and once after read_spef, so each stage is read without and with
# extracted parasitics. The Step A stages are in measurements/item5-stepa/
# anatomy.tcl; this file adds the split of the LUT stage at the mid-level
# register ADR-0007 Decision section 2.2 asks for.
#
# The stages are located by cell, not by generated name: the input pipeline
# register is the set of top-level flip-flops; inside each g_slice[*] the
# BEL output register is the flip-flop whose output (through any buffer the
# repair inserted) reaches the switch matrix u_sm, and every other flip-flop
# of the slice -- the four level-1 results, the level-2 select, the enable
# and the reset -- is the mid-level register.
#
#   stage1-port    input / cfg port -> u_sm input mux -> input register
#   stage1-loop    BEL output register -> u_sm input mux -> input register
#   lut1           input register -> LUT4 mux level 1 -> mid-level register
#   lut1-cfg       LUT-init cfg port -> LUT4 mux level 1 -> mid-level register
#   lut2           mid-level register -> LUT4 mux level 2, enable / reset
#                  network -> BEL output register
#   lut2-cfg       LUT-init cfg port -> LUT4 mux level 2 -> BEL output register
#   output         BEL output register -> u_sm output mux -> output port
#   track-hop      input port -> u_sm output mux -> output port (the
#                  single-cycle track-to-track hop, unchanged by Step B)
#
# For each stage: the worst setup path in full, then every endpoint whose
# setup slack is <= 0 (format end), then the worst hold path. Nothing here
# changes a constraint: the clock period and I/O delays are klt's own.

# The DEF is flat: the BEL output register of slice i is the flip-flop whose
# instance name carries g_slice, the input register the flip-flops outside.
set pipe_ffs {}
foreach klt_ff [get_cells -hierarchical -filter {ref_name =~ *dff*}] {
    if {[string match *g_slice* [get_full_name $klt_ff]]} { lappend slice_all $klt_ff } else { lappend pipe_ffs $klt_ff }
}

# the mid-level register of a slice is every flip-flop whose output never
# reaches the switch matrix (followed through single-input buffers); the
# one whose output does is the BEL output register
proc klt_reaches_u_sm {net} {
    set stack [list $net]
    set seen {}
    while {[llength $stack] > 0} {
        set n [lindex $stack 0]
        set stack [lrange $stack 1 end]
        set fn [get_full_name $n]
        if {[lsearch -exact $seen $fn] >= 0} { continue }
        lappend seen $fn
        foreach klt_lp [get_pins -of_objects $n -filter {direction == input}] {
            if {[string match "u_sm/*" [get_full_name $klt_lp]]} { return 1 }
            set klt_cell [get_cells -of_objects $klt_lp]
            if {[llength $klt_cell] != 1} { continue }
            if {[llength [get_pins -of_objects $klt_cell -filter {direction == input}]] == 1 &&
                [llength [get_pins -of_objects $klt_cell -filter {direction == output}]] == 1} {
                foreach klt_op [get_pins -of_objects $klt_cell -filter {direction == output}] {
                    lappend stack [get_nets -of_objects $klt_op]
                }
            }
        }
    }
    return 0
}
set slice_ffs {}
set mid_ffs {}
foreach klt_ff $slice_all {
    set klt_q [get_pins -of_objects $klt_ff -filter {full_name =~ */Q}]
    if {[klt_reaches_u_sm [get_nets -of_objects $klt_q]]} { lappend slice_ffs $klt_ff } else { lappend mid_ffs $klt_ff }
}
set pipe_d   [get_pins -of_objects $pipe_ffs  -filter {full_name =~ */D}]
set slice_d  [get_pins -of_objects $slice_ffs -filter {full_name =~ */D}]
set mid_d    [get_pins -of_objects $mid_ffs -filter {full_name =~ */D}]
set slice_q  [get_pins -of_objects $slice_ffs -filter {full_name =~ */Q}]
set inputs_noclk {}
foreach klt_port [all_inputs] {
    if {[get_full_name $klt_port] ne "clk"} { lappend inputs_noclk $klt_port }
}
puts "KLT_STAGES input_register_flops [llength $pipe_ffs] bel_output_register_flops [llength $slice_ffs] mid_level_register_flops [llength $mid_ffs]"

proc klt_stage {name args} {
    puts "===KLT_STAGE_BEGIN $name==="
    if {[catch {report_checks -path_delay max -digits 6 -format full_clock_expanded \
                    -group_path_count 1 -endpoint_path_count 1 {*}$args} klt_err]} {
        puts "ERROR $klt_err"
    }
    puts "--- $name: endpoints with setup slack <= 0 ---"
    if {[catch {report_checks -path_delay max -format end -group_path_count 1000 \
                    -endpoint_path_count 1 -slack_max 0.0 {*}$args} klt_err]} {
        puts "ERROR $klt_err"
    }
    puts "--- $name: worst hold path ---"
    if {[catch {report_checks -path_delay min -digits 6 -format full_clock_expanded \
                    -group_path_count 1 -endpoint_path_count 1 {*}$args} klt_err]} {
        puts "ERROR $klt_err"
    }
    puts "===KLT_STAGE_END $name==="
}

klt_stage stage1-port -to $pipe_d -from $inputs_noclk
klt_stage stage1-loop -to $pipe_d -from $slice_q
klt_stage lut1       -to $mid_d -from $pipe_ffs
klt_stage lut1-cfg   -to $mid_d -from $inputs_noclk
klt_stage lut2       -to $slice_d -from $mid_ffs
klt_stage lut2-cfg   -to $slice_d -from $inputs_noclk
klt_stage output     -to [all_outputs] -from $slice_q
klt_stage track-hop  -to [all_outputs] -from $inputs_noclk
puts "KLT_STAGES_END"
