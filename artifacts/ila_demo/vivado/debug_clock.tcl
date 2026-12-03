# Runs inside implementation, so these settings persist in the routed design.
set hub [get_debug_cores -quiet dbg_hub]
if {[llength $hub] != 1} {
   error "Expected one 7-series debug hub"
}
set_property C_CLK_INPUT_FREQ_HZ 100000000 $hub
set_property C_ENABLE_CLK_DIVIDER false $hub
