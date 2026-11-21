# Export layout reports requested by the lab manual.
set f [open power-pins.tsv w]
puts $f "instance\tmaster\tdomain\tpin\tnet\tport\tlayer\tx0\ty0\tx1\ty1"
foreach inst [get_db insts] {
    set name [get_db $inst .name]
    set master [get_db $inst .base_cell.name]
    set domain [get_db $inst .power_domain.name]
    foreach pin [get_db $inst .pg_pins] {
        set pname [get_db $pin .base_name]
        set net [get_db $pin .net.name]
        foreach port [get_db $pin .pg_base_pin.physical_pins] {
            foreach ls [get_db $port .layer_shapes] {
                foreach shape [get_db $ls .shapes] {
                    foreach rect [get_db $shape .rect] {
                        set global [get_transform_shapes -inst $inst -local_pt $rect]
                        puts $f [join [concat [list $name $master $domain $pname $net [get_db $port .port_number] [get_db $ls .layer.name]] $global] "\t"]
                    }
                }
            }
        }
    }
}
close $f
set markers_report [open final-markers.rpt w]
puts $markers_report "Remaining markers: [llength [get_db markers]]"
foreach marker [get_db markers] {
    puts $markers_report "[get_db $marker .subtype]: [get_db $marker .message]"
}
close $markers_report
set f [open power-vias.tsv w]
puts $f "net\tvia\tbottom\tcut\ttop\tcount"
foreach net [get_db nets -if {.name == VDD || .name == VSS || .name == VDDIO || .name == VDDA}] {
    set counts [dict create]
    foreach via [get_db $net .special_vias] {
        dict incr counts [get_db $via .via_def]
    }
    dict for {def count} $counts {
        puts $f [join [list [get_db $net .name] [get_db $def .name] [get_db $def .bottom_layer.name] [get_db $def .cut_layer.name] [get_db $def .top_layer.name] $count] "\t"]
    }
}
close $f
set f [open power-rows.tsv w]
puts $f "row\tsite\torientation\tbbox\tsite_size"
foreach row [get_db rows] {
    puts $f [join [list [get_db $row .name] [get_db $row .site.name] [get_db $row .orient] [get_db $row .rect] [get_db $row .site.size]] "\t"]
}
close $f
