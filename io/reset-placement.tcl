# Adapted from chipyard-working a5ce7147d3d69b4724175830825dae4431639189 hammer-driver.
proc place_reset_level_shifter {} {
set tap [get_db insts IO_FILLER_RESET_TAP]
set ls  [get_db insts frame/reset_level_shifter]
if {$tap eq ""} {
    error "Missing IO_FILLER_RESET_TAP"
}
if {$ls eq ""} {
    error "Missing reset level shifter"
}
set_db $ls .orient r0
set tap_bbox [lindex [get_db $tap .bbox] 0]
lassign $tap_bbox tap_llx tap_lly tap_urx tap_ury
puts "Reset cell bbox:"
puts "  ll = ($tap_llx, $tap_lly)"
puts "  ur = ($tap_urx, $tap_ury)"
set ls_width 8.160
set ls_height 8.140
puts "Reset LS master size: ${ls_width} x ${ls_height}"
set x_offset 1.260
set y_offset 3.455
set tap_center_x [expr {
    ($tap_llx + $tap_urx) / 2.0
}]
set ls_x [expr {
    $tap_center_x - $ls_width / 2.0 + $x_offset
}]
set ls_y [expr {
    max($tap_ury + $y_offset, [get_db current_design .core_bbox.ll.y] + 8.280)
}]
set_db $ls .location [list $ls_x $ls_y]
set_db $ls .place_status fixed
create_place_halo -insts frame/reset_level_shifter -halo_deltas {2 2 2 2}
create_route_halo -inst frame/reset_level_shifter -bottom_layer li1 -top_layer met1 -space 2.0
puts "Reset LS placed at [get_db $ls .location]"
puts "Reset LS bbox: [get_db $ls .bbox]"
}

proc place_por {} {
set por_inst "frame/por"
set por_right_anchor 66.580
set por_above_core    8.280
set por_objs [get_db insts $por_inst]
if {[llength $por_objs] != 1} {
    error [format \
        "Expected exactly one PoR instance named '%s'; found %d: %s" \
        $por_inst \
        [llength $por_objs] \
        $por_objs]
}
set por_obj [lindex $por_objs 0]
set core_urx [get_db current_design .core_bbox.ur.x]
set core_lly [get_db current_design .core_bbox.ll.y]
if {$core_urx eq "" || $core_lly eq ""} {
    error "The core bounding box has not been created before place_por"
}
set por_x [expr {$core_urx - $por_right_anchor}]
set por_y [expr {$core_lly + $por_above_core}]
puts [format \
    "place_por: core_urx=%.3f core_lly=%.3f" \
    $core_urx \
    $core_lly]
puts [format \
    "place_por: placing %s at {%.3f %.3f}, orient=mx, status=fixed" \
    $por_inst \
    $por_x \
    $por_y]
place_inst \
    $por_inst \
    [list $por_x $por_y] \
    mx \
    -fixed
create_place_halo \
    -insts $por_inst \
    -halo_deltas {10.120 0.000 0.000 11.350}
create_route_halo \
    -inst $por_inst \
    -bottom_layer li1 \
    -top_layer met3 \
    -space 2.000
set por_obj [lindex [get_db insts $por_inst] 0]
puts [format \
    "place_por: final bbox=%s place_status=%s" \
    [get_db $por_obj .bbox] \
    [get_db $por_obj .place_status]]
if {[get_db $por_obj .place_status] ne "fixed"} {
    error [format \
        "PoR instance '%s' was not fixed after place_inst" \
        $por_inst]
}
}
