# Route between the core-facing M2 accesses of the existing reset pad.
# Its side M3 TIE_WEAK_HI_H access is enclosed by M3 obstruction geometry.
# No pin/obstruction changes or DRC waivers.
set reset_inst [get_db insts frame/reset_cell]
if {[get_db $reset_inst .base_cell.name] ne "sky130_fd_io__top_xres4v2" ||
    [get_db $reset_inst .orient] ne "r180"} {
    error "Reset pull-up route requires the prepared top_xres4v2 reset placement"
}
lassign [lindex [get_db $reset_inst .bbox] 0] reset_x reset_y reset_urx reset_ury
set tie_x [expr {$reset_x + 2.270}]
set pad_x [expr {$reset_x + 56.900}]
set escape_y [expr {$reset_ury + 3.280}]
foreach rect [list \
    [list [expr {$tie_x - 0.070}] [expr {$reset_ury - 0.165}] [expr {$tie_x + 0.070}] [expr {$escape_y + 0.070}]] \
    [list [expr {$tie_x - 0.070}] [expr {$escape_y - 0.070}] [expr {$pad_x + 0.070}] [expr {$escape_y + 0.070}]] \
    [list [expr {$pad_x - 0.070}] [expr {$reset_ury - 0.280}] [expr {$pad_x + 0.070}] [expr {$escape_y + 0.070}]]] {
    create_shape -net frame/reset_pullup -layer met2 -rect $rect -status fixed
}
set_route_attributes -nets frame/reset_pullup -skip_routing true
