# anatomy.tcl -- per-stage split of the worst setup path of the two-stage
# tile at one corner, played under OpenROAD after the header of klt's own
# generated ss_125C_1v62 STA script (read_lef, read_def, read_liberty, the
# pre-registered clock and I/O delays; see measurements/item5-stepa/run.sh,
# `stages` phase). Appended once without the SPEF (LEF) and once after
# read_spef, so each stage is read without and with extracted parasitics.
#
# The stages are the ones ADR-0007 Decision §2.1 names, located by cell
# rather than by generated name: the input pipeline register is the set of
# top-level flip-flops, the BEL output register the flip-flop inside each
# g_slice[*] instance.
#
#   stage1-port    input / cfg port -> u_sm input mux -> input register
#   stage1-loop    BEL output register -> u_sm input mux -> input register
#   lut            input register -> LUT4 mux tree -> BEL output register
#   lut-cfg        LUT-init cfg port -> LUT4 mux tree -> BEL output register
#   output         BEL output register -> u_sm output mux -> output port
#   track-hop      input port -> u_sm output mux -> output port (the
#                  single-cycle track-to-track hop, unchanged by Step A)
#
# For each stage: the worst setup path in full, then every endpoint whose
# setup slack is <= 0 (format end), then the worst hold path. Nothing here
# changes a constraint: the clock period and I/O delays are klt's own.

# The DEF is flat: the BEL output register of slice i is the flip-flop whose
# instance name carries g_slice, the input register the flip-flops outside.
set pipe_ffs {}
foreach klt_ff [get_cells -hierarchical -filter {ref_name =~ *dff*}] {
    if {[string match *g_slice* [get_full_name $klt_ff]]} { lappend slice_ffs $klt_ff } else { lappend pipe_ffs $klt_ff }
}
set pipe_d   [get_pins -of_objects $pipe_ffs  -filter {full_name =~ */D}]
set slice_d  [get_pins -of_objects $slice_ffs -filter {full_name =~ */D}]
set slice_q  [get_pins -of_objects $slice_ffs -filter {full_name =~ */Q}]
set inputs_noclk {}
foreach klt_port [all_inputs] {
    if {[get_full_name $klt_port] ne "clk"} { lappend inputs_noclk $klt_port }
}
puts "KLT_STAGES input_register_flops [llength $pipe_ffs] bel_output_register_flops [llength $slice_ffs]"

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
klt_stage lut        -to $slice_d -from $pipe_ffs
klt_stage lut-cfg    -to $slice_d -from $inputs_noclk
klt_stage output     -to [all_outputs] -from $slice_q
klt_stage track-hop  -to [all_outputs] -from $inputs_noclk
puts "KLT_STAGES_END"
