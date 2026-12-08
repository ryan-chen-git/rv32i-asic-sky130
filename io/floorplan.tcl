# Reference pad placement, IO fillers and VDD/VSS ring.
set io_dir [file dirname [info script]]
read_io_file [file join $io_dir chip.io] -no_die_size_adjust
set gpios [get_db insts -if {.base_cell.name == sky130_ef_io__gpiov2_pad_wrapped}]
if {[llength $gpios] != 44} {error "Expected 44 GPIOs plus one reset"}
if {[llength [get_db insts frame/reset_cell]] != 1} {error "Missing dedicated reset pad"}
set expected {frame/reset_cell}
for {set i 0} {$i < 44} {incr i} {lappend expected [format {frame/gpio[%d]} $i]}
set actual [concat [get_db $gpios .name] [get_db [get_db insts frame/reset_cell] .name]]
if {[lsort $actual] ne [lsort $expected]} {error "Netlist/placement pad names differ"}
if {[llength [get_db insts clamp_*]] != 18} {error "Expected 18 clamp pads"}
foreach inst [concat $gpios [get_db insts frame/reset_cell]] {
    if {[get_db $inst .place_status] ne "fixed"} {error "Pad was not matched by chip.io: $inst"}
}
set io_fillers {sky130_ef_io__connect_vcchib_vccd_and_vswitch_vddio_and_vssio_vssa_vssd_slice_20um sky130_ef_io__com_bus_slice_10um sky130_ef_io__com_bus_slice_5um sky130_ef_io__com_bus_slice_1um}
foreach {side orient} {top r0 right r270 bottom r180 left r90} {
    add_io_fillers -prefix IO_FILLER -io_ring 1 -cells $io_fillers -side $side -filler_orient $orient
}
set_db [get_db insts IO_FILLER_*] .place_status fixed
# Physical-only clamp/filler instances now exist: reapply the adapted CPF.
read_power_intent -cpf power_spec.cpf
commit_power_intent
connect_global_net VDDIO -netlist_override -power_domain HV -pin_base_name VPB -type pg_pin
connect_global_net VDD -netlist_override -power_domain AO -pin_base_name VPB -type pg_pin
connect_global_net VSS -netlist_override -power_domain HV -pin_base_name VNB -type pg_pin
connect_global_net VSS -netlist_override -power_domain AO -pin_base_name VNB -type pg_pin
# Copied from active upstream efabless_ring_io().
add_rings -follow io -layer met5 -nets {VDD VSS} -offset 5 -width 13 -spacing 3
route_special -connect pad_pin -nets {VDD VSS} -detailed_log
set_dont_touch [get_db [get_db pins -if {.name == *TIE*ESD}] .net]
foreach net {frame/amux_a frame/amux_b} {set_route_attributes -nets $net -skip_routing true}
source [file join $io_dir reset-pullup.tcl]
set_db design_bottom_routing_layer met1
set_db design_top_routing_layer met5
set_route_attributes -nets * -bottom_preferred_routing_layer 2 -top_preferred_routing_layer 5 -preferred_routing_layer_effort high
source [file join $io_dir reset-placement.tcl]
place_reset_level_shifter
place_por
source [file join $io_dir power.tcl]
route_por_power
set report [open dimensions.rpt w]
puts $report "DIE: [get_db current_design .bbox]"
puts $report "CORE: [get_db current_design .core_bbox]"
puts $report "GPIOs: [llength $gpios]; dedicated reset: [llength [get_db insts frame/reset_cell]]"
foreach inst [get_db insts -if {.is_pad || .base_cell.name == simple_por || .base_cell.name == sky130_fd_sc_hvl__lsbufhv2lv_1}] {
    puts $report "[get_db $inst .name] [get_db $inst .base_cell.name] [get_db $inst .bbox] [get_db $inst .orient] [get_db $inst .place_status]"
}
close $report
