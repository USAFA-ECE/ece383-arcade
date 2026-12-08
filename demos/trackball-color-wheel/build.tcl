set_param general.maxThreads 2
set src [file dirname [file normalize [info script]]]
set out [file normalize [expr {[llength $argv] ? [lindex $argv 0] : "$src/build"}]]
file mkdir $out
cd $out
read_verilog -sv $src/trackball_color_wheel.sv
read_xdc $src/nexys_video.xdc
synth_design -top trackball_color_wheel -part xc7a200tsbg484-1
opt_design
place_design
route_design
report_timing_summary -report_unconstrained -file timing.rpt
report_drc -file drc.rpt
report_io -file io.rpt
report_utilization -file utilization.rpt
foreach kind {max min} {
    set path [get_timing_paths -delay_type $kind -max_paths 1]
    if {![llength $path] || [get_property SLACK $path]<0} {error "Failed $kind timing"}
}
if {[get_property PACKAGE_PIN [get_ports trackball_led_data]] ne "AB18"} {error "Wrong LED pin"}
write_checkpoint -force routed.dcp
write_bitstream -force Demo_TrackballColorWheel.bit
exit
