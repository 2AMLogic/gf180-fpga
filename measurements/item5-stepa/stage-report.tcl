# The stage lists select paths under the graded clock and I/O constraints.
set inputs_noclk {}
foreach klt_port [all_inputs] {
    if {[get_full_name $klt_port] ne "clk"} { lappend inputs_noclk $klt_port }
}

proc klt_stage {name args} {
    puts "===KLT_STAGE_BEGIN $name==="
    report_checks -path_delay max -digits 6 -format full_clock_expanded \
        -group_path_count 1 -endpoint_path_count 1 {*}$args
    puts "--- $name: endpoints with setup slack <= 0 ---"
    report_checks -path_delay max -format end -group_path_count 1000 \
        -endpoint_path_count 1 -slack_max 0.0 {*}$args
    puts "--- $name: worst hold path ---"
    report_checks -path_delay min -digits 6 -format full_clock_expanded \
        -group_path_count 1 -endpoint_path_count 1 {*}$args
    puts "===KLT_STAGE_END $name==="
}
