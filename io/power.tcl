# Copied active Tcl from upstream; revisions and adaptations in README.md.
# Reset/PoR now sit inside the core. Pad-bus/ring Y landings retain their
# verified coordinates on this 3588 x 5188 frame; macro-side ends track placement.

proc power_rail_straps_no_tapcells {} {

# Power strap definition for layer met1 (rails):
# should be .14

reset_db -category add_stripes

# M1-only stripe generation. Do not generate vias during this add_stripes
# operation; M1<->M2 vias are added explicitly afterward.
set_db add_stripes_stacked_via_bottom_layer met1
set_db add_stripes_stacked_via_top_layer met1

# set_db add_stripes_spacing_from_block 4.0
# set_db add_stripes_spacing_from_block 0.0 

# set_db add_stripes_ignore_block_check false

# set_db add_stripes_ignore_drc true

set rail_width       0.400
set rail_spacing     3.740
set same_net_pitch   8.280

puts "  rail width:       $rail_width"
puts "  rail spacing:     $rail_spacing"
puts "  same-net pitch:   $same_net_pitch"
puts "  core bbox:        [get_db designs .core_bbox]"

add_stripes     -nets {VDD VSS}     -layer met1     -direction horizontal     -start_from bottom     -start_offset     -0.200     -width $rail_width     -spacing $rail_spacing     -set_to_set_distance $same_net_pitch     -switch_layer_over_obs false     -max_same_layer_jog_length 2.0     -pad_core_ring_top_layer_limit met1     -pad_core_ring_bottom_layer_limit met1     -block_ring_top_layer_limit met1     -block_ring_bottom_layer_limit met1     -use_wire_group 0     -snap_wire_center_to_grid none
    
reset_db -category add_stripes
}

proc connect_core_stripes_to_ring {} {

route_special -connect floating_stripe -floating_stripe_target ring -nets {VDD VSS} -stripe_layer_range {met4 met5} -allow_jogging 0 -layer_change_range {met3 met5} -crossover_via_layer_range {met3 met5} -detailed_log
}

# A cell pin under a met2 strap can only escape on met1, across a rail.
proc block_placement_under_met2_straps {{margin 0.5}} {
lassign [lindex [get_db designs .core_bbox] 0] cx0 cy0 cx1 cy1
set rects {}
foreach w [get_db [get_db nets {VDD VSS}] .special_wires -if {.layer.name == met2 && .shape == stripe}] {
    lassign [lindex [get_db $w .rect] 0] x0 y0 x1 y1
    if {$x0 < $cx0 || $x1 > $cx1 || $y0 < $cy0 || $y1 > $cy1} continue
    lappend rects [list [expr {$x0 - $margin}] $y0 [expr {$x1 + $margin}] $y1]
}
create_place_blockage -type hard -name pg_met2_keepout -rects $rects
puts "block_placement_under_met2_straps: [llength $rects] blockages"
}

proc route_reset_level_shifter_power {} {

set tap [get_db insts IO_FILLER_RESET_TAP]
set ls  [get_db insts frame/reset_level_shifter]

if {$tap eq "" || $ls eq ""} {
    error "Missing IO_FILLER_RESET_TAP or reset level shifter"
}

# ----------------------------------------------------------------------
# This is a translated copy of the working stac-hv-routing.def geometry.
#
# Assumptions:
#   - tap master is sky130_ef_io__com_bus_slice_20um
#   - tap is on the bottom side with its expected orientation
#   - level shifter orientation is R0
#   - level-shifter power-pin geometry is unchanged
# ----------------------------------------------------------------------

# Common UI bbox format:
#   {lower_left_x lower_left_y upper_right_x upper_right_y}
set tap_bbox [lindex [get_db $tap .bbox] 0]
lassign $tap_bbox tap_llx tap_lly tap_urx tap_ury

puts "Reset cell bbox:"
puts "  ll = ($tap_llx, $tap_lly)"
puts "  ur = ($tap_urx, $tap_ury)"

set ls_location [lindex [get_db $ls .location] 0]
lassign $ls_location ls_x ls_y

puts "Tap bbox:   $tap_bbox"
puts "LS origin:  $ls_location"

# Create one fixed rectangular special-net shape.
proc add_fixed_pg_rect {net layer x0 y0 x1 y1} {
    set shape [create_shape \
        -net $net \
        -layer $layer \
        -rect [list $x0 $y0 $x1 $y1] \
        -status fixed]

    return $shape
}

# Add power vias inside a local rectangular area.
proc add_pg_vias {net bottom_layer top_layer x y half_size} {
    set area [list \
        [expr {$x - $half_size}] \
        [expr {$y - $half_size}] \
        [expr {$x + $half_size}] \
        [expr {$y + $half_size}]]

    update_power_vias \
        -add_vias 1 \
        -nets [list $net] \
        -bottom_layer $bottom_layer \
        -top_layer $top_layer \
        -area $area
}

# ======================================================================
# VDDIO
#
# Working DEF:
#   bus-side M4->M2 stack:
#       tap_ll + (6.150, 177.890)
#
#   met2 trunk:
#       x = LS origin - 1.030
#
#   LS-side M2->M1 via:
#       LS origin + (-1.030, 4.070)
#
#   three met1 collector bars join the VDDIO pin shapes.
# ======================================================================

set vddio_x      [expr {$ls_x - 1.030}]
set vddio_bus_y  [expr {$tap_lly + 177.890}]
set vddio_top_y  [expr {$ls_y + 4.695}]

# Vertical met2 trunk, width 0.370 um.
add_fixed_pg_rect VDDIO met2 \
    [expr {$vddio_x - 0.185}] \
    [expr {$tap_lly + 175.565}] \
    [expr {$vddio_x + 0.185}] \
    $vddio_top_y

# Three horizontal met1 collector bars from the working DEF.
set collector_x0 [expr {$ls_x - 1.215}]
set collector_x1 [expr {$ls_x + 0.265}]

add_fixed_pg_rect VDDIO met1 \
    $collector_x0 \
    [expr {$ls_y + 3.445}] \
    $collector_x1 \
    [expr {$ls_y + 3.815}]

add_fixed_pg_rect VDDIO met1 \
    $collector_x0 \
    [expr {$ls_y + 3.955}] \
    $collector_x1 \
    [expr {$ls_y + 4.185}]

add_fixed_pg_rect VDDIO met1 \
    $collector_x0 \
    [expr {$ls_y + 4.325}] \
    $collector_x1 \
    [expr {$ls_y + 4.695}]

# I/O bus side: met4 down to met2.
add_pg_vias VDDIO met2 met4 \
    $vddio_x $vddio_bus_y 0.60

# Level-shifter side: met2 down to met1 collector.
add_pg_vias VDDIO met1 met2 \
    $vddio_x [expr {$ls_y + 4.070}] 0.35

# ======================================================================
# VSS
#
# One met2 trunk with four M1->M2 via landings:
#   two near the bottom of the cell
#   two near the top of the cell
# ======================================================================

set vss_x      [expr {$ls_x + 0.185}]
set vss_bus_y  [expr {$tap_lly + 171.840}]
set vss_top_y  [expr {$ls_y + 8.255}]

# Vertical met2 trunk, width 0.370 um.
add_fixed_pg_rect VSS met2 \
    [expr {$vss_x - 0.185}] \
    [expr {$tap_lly + 169.515}] \
    [expr {$vss_x + 0.185}] \
    $vss_top_y

# I/O bus side: met4 down to met2.
add_pg_vias VSS met2 met4 \
    $vss_x $vss_bus_y 0.60

# Four LS-side M1->M2 via locations from the old DEF.
foreach y_offset {-0.015 0.440 7.700 8.155} {
    add_pg_vias VSS met1 met2 \
        $vss_x [expr {$ls_y + $y_offset}] 0.25
}

# ======================================================================
# VDD
#
# Independent right-side met2 trunk to LVPWR.
# ======================================================================

set vdd_x      [expr {$ls_x + 7.590}]
set vdd_bus_y  [expr {$tap_lly + 188.790}]
set vdd_top_y  [expr {$ls_y + 3.305}]

# Vertical met2 trunk, width 0.280 um.
add_fixed_pg_rect VDD met2 \
    [expr {$vdd_x - 0.140}] \
    [expr {$tap_lly + 186.465}] \
    [expr {$vdd_x + 0.140}] \
    $vdd_top_y

# I/O bus side: met4 down to met2.
add_pg_vias VDD met2 met4 \
    $vdd_x $vdd_bus_y 0.60

# LS-side M2->M1 via to LVPWR.
add_pg_vias VDD met1 met2 \
    $vdd_x [expr {$ls_y + 3.165}] 0.30

puts "Completed translated LS power-routing template"
}

proc route_por_power {} {

########################################################################
# Route simple_por PG pins.
#
# Must run after:
#   - the PoR has been placed and fixed
#   - the IO ring/fillers have been created
#   - the VDD/VSS power rings have been created
#
# All coordinates below are relative to the placed PoR origin and
# reproduce the routing in ofo-hv-routing.def.
########################################################################

set por_inst "frame/por"

set por_objs [get_db insts $por_inst]
if {[llength $por_objs] != 1} {
    error [format \
        "Expected exactly one PoR instance named '%s'; found %d" \
        $por_inst [llength $por_objs]]
}

set por_obj [lindex $por_objs 0]

if {[get_db $por_obj .place_status] ne "fixed"} {
    error "PoR instance '$por_inst' must be fixed before power routing"
}

if {[get_db $por_obj .orient] ne "mx"} {
    error [format \
        "PoR instance '%s' must have mx orientation; found '%s'" \
        $por_inst [get_db $por_obj .orient]]
}

lassign [lindex [get_db $por_obj .location] 0] por_x por_y

puts [format \
    "route_por_power: PoR origin={%.3f %.3f}" \
    $por_x $por_y]


########################################################################
# Logical PG attachment
#
# These are safe to retain even when the same associations are expressed
# by CPF, because they make the intended macro-pin mapping explicit.
########################################################################

connect_global_net VDDIO \
    -type pg_pin \
    -pin_base_name vdd3v3 \
    -single_inst $por_inst \
    -override \
    -verbose

connect_global_net VDD \
    -type pg_pin \
    -pin_base_name vdd1v8 \
    -single_inst $por_inst \
    -override \
    -verbose

connect_global_net VSS \
    -type pg_pin \
    -pin_base_name vss3v3 \
    -single_inst $por_inst \
    -override \
    -verbose

connect_global_net VSS \
    -type pg_pin \
    -pin_base_name vss1v8 \
    -single_inst $por_inst \
    -override \
    -verbose


########################################################################
# Create a fixed SPECIALNET wire segment.
########################################################################

proc por_create_shape {net layer width x1 y1 x2 y2} {
    puts [format \
        "route_por_power: %-5s %-4s width=%.3f {%8.3f %8.3f} -> {%8.3f %8.3f}" \
        $net $layer $width $x1 $y1 $x2 $y2]

    return [create_shape \
        -net $net \
        -layer $layer \
        -path_segment [list $x1 $y1 $x2 $y2] \
        -width $width \
        -status FIXED]
}


########################################################################
# Add vias only between local wires belonging to one net.
#
# The area includes:
#   - the newly created PoR route
#   - the existing filler bus or power ring
#
# Selecting a local area avoids adding vias throughout the entire chip.
# Local correction: include macro PG pins, not just selected SPECIALNET wires.
# The upstream selected-wire restriction misses the IO-filler bus landings.
########################################################################

proc por_add_local_vias {
    net bottom_layer top_layer llx lly urx ury
} {
    set area [list $llx $lly $urx $ury]

    set local_wires [get_obj_in_area \
        -obj_type special_wire \
        -areas $area \
        -layers [list $bottom_layer $top_layer]]

    if {[llength $local_wires] == 0} {
        error [format \
            "No special wires found for %s in area %s on {%s %s}" \
            $net $area $bottom_layer $top_layer]
    }

    set net_wires [get_db $local_wires \
        -if ".net.name == $net"]

    if {[llength $net_wires] < 2} {
        error [format \
            "Expected at least two %s special wires in area %s on {%s %s}; found %d" \
            $net $area $bottom_layer $top_layer \
            [llength $net_wires]]
    }

    deselect_obj -all
    select_obj $net_wires

    update_power_vias \
        -add_vias true \
        -between_selected_wires false \
        -nets [list $net] \
        -area $area \
        -bottom_layer $bottom_layer \
        -top_layer $top_layer \
        -orthogonal_only false

    deselect_obj -all
}


########################################################################
# VDDIO: por/vdd3v3
#
# PoR pin is met4.
#
# The short met4 segment touches the macro pin. It drops to a vertical
# met3 trunk, which reaches the VDDIO met4 bus in the 20 um IO filler.
#
# Old absolute DEF geometry:
#   met3: x=3277.200, y=175.565..247.835, width=1.000
#   met4: y=247.035, x=3277.370..3282.005, width=1.600
########################################################################

set vddio_m3_x  [expr {$por_x - 4.440}]
set vddio_m3_y0 175.565
set vddio_m3_y1 [expr {$por_y +  1.875}]

set vddio_m4_x0 [expr {$por_x - 4.270}]
set vddio_m4_x1 [expr {$por_x + 0.365}]
set vddio_m4_y  [expr {$por_y + 1.075}]

por_create_shape \
    VDDIO met3 1.000 \
    $vddio_m3_x $vddio_m3_y0 \
    $vddio_m3_x $vddio_m3_y1

por_create_shape \
    VDDIO met4 1.600 \
    $vddio_m4_x0 $vddio_m4_y \
    $vddio_m4_x1 $vddio_m4_y

por_add_local_vias \
    VDDIO met3 met4 \
    [expr {$por_x - 5.500}] \
    174.460 \
    [expr {$por_x + 1.500}] \
    [expr {$por_y +  3.000}]


########################################################################
# VSS 3.3 V: por/vss3v3
#
# PoR pin is met4.
#
# The short met4 segment touches the wide macro pin. It drops to met3
# and reaches the VSS met4 bus in the same 20 um IO filler.
#
# Old absolute DEF geometry:
#   met3: x=3275.460, y=169.515..250.975, width=1.000
#   met4: y=250.175, x=3274.960..3283.250, width=1.600
########################################################################

set vss33_m3_x  [expr {$por_x - 6.180}]
set vss33_m3_y0 169.515
set vss33_m3_y1 [expr {$por_y +  5.015}]

set vss33_m4_x0 [expr {$por_x - 6.680}]
set vss33_m4_x1 [expr {$por_x + 1.610}]
set vss33_m4_y  [expr {$por_y + 4.215}]

por_create_shape \
    VSS met3 1.000 \
    $vss33_m3_x $vss33_m3_y0 \
    $vss33_m3_x $vss33_m3_y1

por_create_shape \
    VSS met4 1.600 \
    $vss33_m4_x0 $vss33_m4_y \
    $vss33_m4_x1 $vss33_m4_y

por_add_local_vias \
    VSS met3 met4 \
    [expr {$por_x - 7.500}] \
    168.460 \
    [expr {$por_x + 2.500}] \
    [expr {$por_y +  6.000}]


########################################################################
# VDD 1.8 V: por/vdd1v8
#
# The pin is on met4 near the right side of the PoR. A vertical met4
# block wire reaches the met5 VDD ring directly below it.
#
# Old absolute DEF geometry:
#   met4: x=3336.595, y=215.965..247.020, width=1.890
#   met4/met5 via near y=222.465
########################################################################

set vdd18_m4_x  [expr {$por_x + 54.955}]
set vdd18_m4_y0 215.965
set vdd18_m4_y1 [expr {$por_y +  1.060}]

por_create_shape \
    VDD met4 1.890 \
    $vdd18_m4_x $vdd18_m4_y0 \
    $vdd18_m4_x $vdd18_m4_y1

por_add_local_vias \
    VDD met4 met5 \
    [expr {$por_x + 53.000}] \
    214.960 \
    [expr {$por_x + 57.500}] \
    [expr {$por_y +  2.000}]


########################################################################
# VSS 1.8 V: por/vss1v8
#
# The macro pin is on met1 and projects slightly below the nominal
# macro boundary after mx reflection.
#
# The old DEF used:
#   - a short met1 segment out of the pin
#   - a met2 vertical segment
#   - custom elongated M2/M3, M3/M4, and M4/M5 via pillars
#
# Here we build equivalent overlapping metal columns and let Innovus
# generate legal via arrays between them.
########################################################################

set vss18_x      [expr {$por_x - 1.240}]
set vss18_y0     231.965
set vss18_y1     [expr {$por_y -  1.030}]

set vss18_m1_x0  [expr {$por_x - 1.540}]
set vss18_m1_x1  [expr {$por_x + 0.290}]
set vss18_m1_y   [expr {$por_y - 1.375}]

# Short met1 access from the vss1v8 macro pin.
por_create_shape \
    VSS met1 0.690 \
    $vss18_m1_x0 $vss18_m1_y \
    $vss18_m1_x1 $vss18_m1_y

# Vertical stacked-metal pillar into the VSS ring.
por_create_shape \
    VSS met2 0.600 \
    $vss18_x $vss18_y0 \
    $vss18_x $vss18_y1

por_create_shape \
    VSS met3 0.600 \
    $vss18_x $vss18_y0 \
    $vss18_x $vss18_y1

por_create_shape \
    VSS met4 1.420 \
    $vss18_x $vss18_y0 \
    $vss18_x $vss18_y1

por_create_shape \
    VSS met5 1.420 \
    $vss18_x $vss18_y0 \
    $vss18_x $vss18_y1

set vss18_area_llx [expr {$por_x - 2.500}]
set vss18_area_lly 230.960
set vss18_area_urx [expr {$por_x + 1.000}]
set vss18_area_ury [expr {$por_y + 0.000}]

por_add_local_vias \
    VSS met1 met2 \
    $vss18_area_llx $vss18_area_lly \
    $vss18_area_urx $vss18_area_ury

por_add_local_vias \
    VSS met2 met3 \
    $vss18_area_llx $vss18_area_lly \
    $vss18_area_urx $vss18_area_ury

por_add_local_vias \
    VSS met3 met4 \
    $vss18_area_llx $vss18_area_lly \
    $vss18_area_urx $vss18_area_ury

por_add_local_vias \
    VSS met4 met5 \
    $vss18_area_llx $vss18_area_lly \
    $vss18_area_urx $vss18_area_ury


########################################################################
# Final report
########################################################################

puts "route_por_power: completed PoR PG routing"
puts "route_por_power: porb_h was intentionally left for normal routing"

deselect_obj -all
}
