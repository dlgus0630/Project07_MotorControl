# Synthesis child process reads the unchanged ROM files from its run folder.
set demo_root [file normalize [file join [file dirname [info script]] ..]]
foreach path [glob [file join $demo_root data *.mem]] {
   file copy -force $path [file join [pwd] [file tail $path]]
}
