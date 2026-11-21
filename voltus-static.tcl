set par_dir $env(PAR_RUNDIR)
set top     $env(TOP)

set_db design_process_node 130
set_multi_cpu_usage -local_cpu $env(THREADS)
if {[info exists env(POST_ROUTE_DB)]} {
    read_db $env(POST_ROUTE_DB)
} else {
    read_db $par_dir/${top}_FINAL
}
foreach rc [get_db rc_corners .name] {
  set corner [lindex [split $rc .] 0]
  read_spef -rc_corner $rc $par_dir/$top.$corner.par.spef
}

set_db power_method static
read_activity_file -reset -format SAIF -scope $env(TB_DUT) $env(SAIF)
foreach v [get_db analysis_views .name] {
  report_power -view $v -out_dir static.$v
}
exit
