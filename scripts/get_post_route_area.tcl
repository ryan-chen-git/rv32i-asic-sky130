if {[catch {
    set_multi_cpu_usage -local_cpu 1
    read_db $env(FOM_POST_ROUTE_DB)
    report_area
} message]} {
    puts stderr $message
    exit 1
}
exit
