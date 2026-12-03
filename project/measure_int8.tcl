if {$argc != 1 || [lindex $argv 0] ni {parallel serial}} {
    error "Usage: vivado -mode batch -source measure_int8.tcl -tclargs parallel|serial"
}

set variant [lindex $argv 0]
set serial [expr {$variant eq "serial"}]
set project_dir [file dirname [file normalize [info script]]]
set rtl_dir [file join $project_dir project.srcs sources_1 new]

read_verilog -sv [list \
    [file join $rtl_dir int8_lane_product.sv] \
    [file join $rtl_dir int8_dot4.sv] \
    [file join $rtl_dir int8_dot4_clocked.sv] \
    [file join $rtl_dir int8_dot4_serial.sv] \
    [file join $project_dir int8_timing_top.sv]]
read_xdc [file join $project_dir int8_timing.xdc]

synth_design -top int8_timing_top -part xc7k70tfbv676-1 -generic SERIAL=$serial
opt_design
place_design
route_design

report_route_status -file $variant-route.rpt
report_utilization -file $variant-utilization.rpt
report_timing_summary -delay_type min_max -report_unconstrained -check_timing_verbose -file $variant-timing.rpt
puts "INT8 $variant implementation reports written"
