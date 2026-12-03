set demo_root [file normalize [file join [file dirname [info script]] ..]]
if {![string match "2024.2*" [version -short]]} {
   error "This project is verified with Vivado 2024.2"
}
set_param general.maxThreads 2
create_project -force vibration_ila_demo [file join $demo_root build vivado] -part xc7a35tcpg236-1
set_property target_language VHDL [current_project]
set_property simulator_language Mixed [current_project]

# JSON array contains only quoted source paths; preserve its explicit order.
set stream [open [file join $demo_root vivado source_order.json] r]
set source_text [read $stream]
close $stream
foreach quoted [regexp -all -inline {"[^"]+\.vhd"} $source_text] {
   set relative [string range $quoted 1 end-1]
   add_files -norecurse [file join $demo_root $relative]
}
set_property file_type {VHDL 2008} [get_files *.vhd]
add_files -norecurse [glob [file join $demo_root data *.mem]]
set_property file_type {Memory Initialization Files} [get_files *.mem]
add_files -fileset constrs_1 -norecurse [file join $demo_root constraints demo_board.xdc]

source [file join $demo_root vivado probes.tcl]
foreach {name depth specifications} [list ila_wave 16384 $demo_probes::wave ila_infer 2048 $demo_probes::infer] {
   create_ip -name ila -vendor xilinx.com -library ip -version 6.2 -module_name $name
   set settings [list CONFIG.C_MONITOR_TYPE Native CONFIG.C_DATA_DEPTH $depth \
      CONFIG.C_NUM_OF_PROBES [llength $specifications] CONFIG.C_INPUT_PIPE_STAGES 0 \
      CONFIG.C_ADV_TRIGGER false CONFIG.C_EN_STRG_QUAL 0]
   foreach specification $specifications {
      lassign $specification index label width
      lappend settings CONFIG.C_PROBE${index}_WIDTH $width
   }
   set_property -dict $settings [get_ips $name]
   generate_target all [get_ips $name]
   create_ip_run [get_ips $name]
}

set_property top demo_top [current_fileset]
add_files -fileset utils_1 -norecurse [file join $demo_root vivado prepare_memory.tcl]
add_files -fileset utils_1 -norecurse [file join $demo_root vivado debug_clock.tcl]
set_property STEPS.SYNTH_DESIGN.TCL.PRE [file join $demo_root vivado prepare_memory.tcl] [get_runs synth_1]
set_property strategy Performance_Explore [get_runs impl_1]
set_property STEPS.OPT_DESIGN.TCL.POST [file join $demo_root vivado debug_clock.tcl] [get_runs impl_1]
update_compile_order -fileset sources_1
puts "DEMO PROJECT CREATED: [get_property DIRECTORY [current_project]]"
