# ------------------------------------------------------------
# Hardware Manager 사용: Open Target → Auto Connect 후 source
# demo_hw::program
# demo_hw::arm baseline|derate|latch|infer
# 캡처 Full 확인 후 demo_hw::save baseline|derate|latch|infer
# source만으로 보드 프로그램/캡처를 시작하지 않는다.
# ------------------------------------------------------------
namespace eval demo_hw {
   variable root [file normalize [file join [file dirname [info script]] ..]]
   variable live_enabled 0
   variable live_timer {}
   variable live_folder {}
   variable live_frames 0
   variable live_interval 500
}
unset -nocomplain ::env(PYTHONHOME)
unset -nocomplain ::env(PYTHONPATH)
source [file join $demo_hw::root vivado probes.tcl]

namespace eval demo_hw {
   proc program {} {
      variable root
      exec python3 [file join $root tools capture_provenance.py] check-artifacts
      set devices [get_hw_devices -filter {PART =~ xc7a35t*}]
      if {[llength $devices] != 1} {
         error "Connect exactly one intended Artix-7 35T target before programming"
      }
      set device [lindex $devices 0]
      current_hw_device $device
      set_property PROGRAM.FILE [file join $root artifacts vibration_ila_demo.bit] $device
      set_property PROBES.FILE [file join $root artifacts vibration_ila_demo.ltx] $device
      program_hw_devices $device
      refresh_hw_device $device
      puts "Programmed [get_property PART $device] with the matching demo bit/LTX"
   }

   proc core_for {experiment} {
      if {$experiment ni {baseline derate latch infer}} {
         error "Use baseline, derate, latch or infer"
      }
      set pattern *u_ila_wave*
      if {$experiment eq "infer"} {
         set pattern *u_ila_infer*
      }
      set matches {}
      foreach core [get_hw_ilas -of_objects [current_hw_device]] {
         if {[string match -nocase $pattern [get_property INSTANCE_NAME $core]]} {
            lappend matches $core
         }
      }
      if {[llength $matches] != 1} {
         error "Expected one matching ILA; check the programmed bit/LTX"
      }
      return [lindex $matches 0]
   }

   proc probe_for {core index width} {
      foreach probe [get_hw_probes -of_objects $core] {
         if {[get_property PROBE_PORT $probe] == $index &&
             [get_property PROBE_PORT_BIT_COUNT $probe] == $width} {
            return $probe
         }
      }
      error "Missing probe$index width $width; check the bit/LTX pair"
   }

   proc arm {experiment} {
      stop_live
      set core [core_for $experiment]
      set specifications $demo_probes::wave
      set depth 16384
      set position 4096
      if {$experiment eq "infer"} {
         set specifications $demo_probes::infer
         set depth 2048
         set position 128
      } elseif {$experiment eq "latch"} {
         set position 8192
      }
      if {[get_property STATIC.MAX_DATA_DEPTH $core] != $depth} {
         error "ILA depth mismatch"
      }
      set probes [dict create]
      foreach specification $specifications {
         lassign $specification index label width
         dict set probes $label [probe_for $core $index $width]
      }
      reset_hw_ila $core
      set_property CONTROL.DATA_DEPTH $depth $core
      set_property CONTROL.WINDOW_COUNT 1 $core
      set_property CONTROL.CAPTURE_MODE ALWAYS $core
      set_property CONTROL.TRIGGER_CONDITION AND $core
      set_property CONTROL.TRIGGER_POSITION $position $core
      switch -- $experiment {
         baseline {
            set_property TRIGGER_COMPARE_VALUE {eq1'b1} [dict get $probes armed]
            set_property TRIGGER_COMPARE_VALUE {eq1'b0} [dict get $probes warning]
            set_property TRIGGER_COMPARE_VALUE {eq1'b0} [dict get $probes fault_latched]
            set_property TRIGGER_COMPARE_VALUE {eq13'u2048} [dict get $probes requested_duty]
            set_property TRIGGER_COMPARE_VALUE {eq1'bR} [dict get $probes pwm]
         }
         derate {
            set_property TRIGGER_COMPARE_VALUE {eq1'bR} [dict get $probes derated]
         }
         latch {
            set_property TRIGGER_COMPARE_VALUE {eq1'bR} [dict get $probes fault_latched]
            set_property TRIGGER_COMPARE_VALUE {eq2'b01} [dict get $probes fault_cause]
         }
         infer {
            set_property TRIGGER_COMPARE_VALUE {eq1'bR} [dict get $probes inference_start]
         }
      }
      run_hw_ila $core
      puts "ARMED $experiment: operate the board button; wait for Full before saving"
      return $core
   }

   proc save {experiment} {
      variable root
      set core [core_for $experiment]
      set state [string toupper [get_property STATUS.CORE_STATUS $core]]
      if {$state ne "FULL"} {
         error "ILA state is $state; wait for Full (disable Auto Re-Trigger before saving)"
      }
      set base [file join $root captures [clock format [clock seconds] -format %Y%m%d_%H%M%S]_$experiment]
      set folder $base
      set suffix 1
      while {[file exists $folder]} {
         set folder ${base}_$suffix
         incr suffix
      }
      file mkdir $folder
      set data [upload_hw_ila_data $core]
      display_hw_ila_data $data
      write_hw_ila_data [file join $folder capture.ila] $data
      write_hw_ila_data -csv_file [file join $folder capture.csv] $data
      write_hw_ila_data -vcd_file [file join $folder capture.vcd] $data
      set part [get_property PART [current_hw_device]]
      set instance [get_property INSTANCE_NAME $core]
      exec python3 [file join $root tools capture_provenance.py] record \
         --folder $folder --experiment $experiment --part $part --core $instance
      puts "SAVED $folder; place the matching screenshot/video in this folder"
      return $folder
   }

   # 영상용 연속 갱신: 실제 ILA를 즉시 트리거해 매번 새 데이터를 읽는다.
   # DUT 상태에는 관여하지 않으며, 정지 LOW에서도 캡처 클럭은 계속 돈다.
   proc live {{interval_ms 500}} {
      variable root
      variable live_enabled
      variable live_folder
      variable live_frames
      variable live_interval
      variable live_timer
      stop_live
      if {![string is integer -strict $interval_ms] || $interval_ms < 250} {
         error "Use a refresh interval of at least 250 ms"
      }
      exec python3 [file join $root tools capture_provenance.py] check-artifacts
      set core [core_for baseline]
      reset_hw_ila $core
      set_property CONTROL.DATA_DEPTH 16384 $core
      set_property CONTROL.TRIGGER_POSITION 0 $core
      set_property CONTROL.CAPTURE_MODE ALWAYS $core
      set live_folder [file join $root captures [clock format [clock seconds] -format %Y%m%d_%H%M%S]_live]
      if {[file exists $live_folder]} {error "Live folder already exists; retry after one second"}
      file mkdir $live_folder
      file copy [file join $root artifacts build_manifest.json] [file join $live_folder build_manifest.json]
      set stream [open [file join $live_folder session_info.txt] w]
      puts $stream "board=Digilent Basys 3"
      puts $stream "part=[get_property PART [current_hw_device]]"
      puts $stream "source=Vivado hardware ILA immediate-trigger captures"
      puts $stream "clock_hz=100000000 depth=16384"
      close $stream
      set live_frames 0
      set live_interval $interval_ms
      set live_enabled 1
      run_hw_ila -trigger_now $core
      set live_timer [after 100 demo_hw::live_poll]
      puts "LIVE started. Press BTNR for the normal/warn/derate/latch sequence. Stop: demo_hw::stop_live"
   }

   proc live_poll {} {
      variable live_enabled
      variable live_folder
      variable live_frames
      variable live_interval
      variable live_timer
      if {!$live_enabled} {return}
      if {[catch {
         set core [core_for baseline]
         if {[string toupper [get_property STATUS.CORE_STATUS $core]] eq "FULL"} {
            set data [upload_hw_ila_data $core]
            display_hw_ila_data $data
            write_hw_ila_data [file join $live_folder [format frame_%04d.ila $live_frames]] $data
            set stream [open [file join $live_folder frames.tsv] a]
            puts $stream "$live_frames\t[clock milliseconds]"
            close $stream
            incr live_frames
            run_hw_ila -trigger_now $core
         }
      } message]} {
         set live_enabled 0
         puts "LIVE stopped: $message"
         return
      }
      set live_timer [after $live_interval demo_hw::live_poll]
   }

   proc stop_live {} {
      variable live_enabled
      variable live_timer
      variable live_folder
      variable live_frames
      set was_active $live_enabled
      set live_enabled 0
      if {$live_timer ne {}} {
         after cancel $live_timer
         set live_timer {}
      }
      if {$was_active} {
         catch {stop_hw_ila [core_for baseline]}
         puts "LIVE stopped: $live_frames real ILA frames saved in $live_folder"
      }
   }
}
