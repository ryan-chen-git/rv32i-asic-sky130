set par_dir $env(PAR_RUNDIR)
set top     $env(TOP)

read_db $par_dir/${top}_FINAL

foreach rc [get_db rc_corners .name] {
  set corner [lindex [split $rc .] 0]
  set spef $par_dir/$top.$corner.par.spef
  if {[file exists $spef]} {
    read_spef -rc_corner $rc $spef
  } else {
    puts "WARNING: no SPEF for RC corner $rc ($spef)"
  }
}

set views [get_db analysis_views .name]

foreach v $views {
  report_power -view $v -out_file default_activity.$v.rpt
}

if {[info exists env(POWER_WAVEFORM)] && $env(POWER_WAVEFORM) ne ""} {
  read_activity_file -reset -format [string toupper [string trimleft [file extension $env(POWER_WAVEFORM)] .]] \
    -scope $env(TB_DUT) -start $env(POWER_START) -end $env(POWER_END) $env(POWER_WAVEFORM)
  foreach v $views {
    report_power -view $v -out_file waveform.$v.rpt
  }
}

exit
