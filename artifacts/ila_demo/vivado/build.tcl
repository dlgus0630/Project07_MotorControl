set demo_root [file normalize [file join [file dirname [info script]] ..]]
unset -nocomplain ::env(PYTHONHOME)
unset -nocomplain ::env(PYTHONPATH)
if {[catch {exec python3 [file join $demo_root tools demo_flow.py] gate} result]} {
   error $result
}
source [file join $demo_root vivado create_project.tcl]
launch_runs synth_1 -jobs 1
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {
   error "Demo synthesis failed"
}
open_run synth_1
set hub [get_debug_cores -quiet dbg_hub]
if {[llength $hub] != 1} {
   error "Expected a 7-series debug hub"
}
close_design

launch_runs impl_1 -to_step route_design -jobs 1
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {
   error "Demo implementation failed"
}
open_run impl_1
set out [file join $demo_root artifacts]
file mkdir $out
report_utilization -file [file join $out utilization.rpt]
report_timing_summary -report_unconstrained -file [file join $out timing.rpt]
report_drc -file [file join $out drc.rpt]
report_route_status -file [file join $out route_status.rpt]
set slacks [dict create]
foreach delay_type {max min} {
   set worst [get_timing_paths -delay_type $delay_type -max_paths 1]
   if {[llength $worst] != 1 || [get_property SLACK $worst] < 0} {
      error "Demo timing failed ($delay_type); inspect artifacts/timing.rpt"
   }
   dict set slacks $delay_type [get_property SLACK $worst]
}
if {[llength [get_drc_violations -quiet -filter {SEVERITY == Error}]] > 0} {
   error "Demo DRC errors; bitstream blocked"
}
write_checkpoint -force [file join $out demo_routed.dcp]
write_debug_probes -force [file join $out vibration_ila_demo.ltx]
write_bitstream -force [file join $out vibration_ila_demo.bit]
set stream [open [file join $out implementation_summary.json] w]
puts $stream [format {{"part":"xc7a35tcpg236-1","clock_hz":100000000,"setup_slack_ns":%.3f,"hold_slack_ns":%.3f,"debug_cores":%d}} \
   [dict get $slacks max] [dict get $slacks min] [llength [get_debug_cores]]]
close $stream
exec python3 [file join $demo_root tools capture_provenance.py] finalize-build
puts "DEMO BUILD COMPLETE: $out"
