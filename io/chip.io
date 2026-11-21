(global
  version = 3
  io_order = "default"
)
(row_margin
  (top
    (io_row
      ring_number = 1
      margin = 0
    )
  )
  (right
    (io_row
      ring_number = 1
      margin = 0
    )
  )
  (bottom
    (io_row
      ring_number = 1
      margin = 0
    )
  )
  (left
    (io_row
      ring_number = 1
      margin = 0
    )
  )
)
(iopad
  (topleft
    (locals
      ring_number = 1
    )
    (inst
      name = "corner_topleft"
      orientation = R90
      cell = "sky130_ef_io__corner_pad"
    )
  )
  (topright
    (locals
      ring_number = 1
    )
    (inst
      name = "corner_topright"
      orientation = R0
      cell = "sky130_ef_io__corner_pad"
    )
  )
  (bottomright
    (locals
      ring_number = 1
    )
    (inst
      name = "corner_bottomright"
      orientation = R270
      cell = "sky130_ef_io__corner_pad"
    )
  )
  (bottomleft
    (locals
      ring_number = 1
    )
    (inst
      name = "corner_bottomleft"
      orientation = R180
      cell = "sky130_ef_io__corner_pad"
    )
  )
  (top
    (locals
      ring_number = 1
    )
    (inst
      orientation = R0
      offset = 381
      name = "frame/gpio[15]"
    )
    (inst
      orientation = R0
      offset = 638
      name = "frame/gpio[16]"
    )
    (inst
      orientation = R0
      offset = 895
      name = "frame/gpio[17]"
    )
    (inst
      orientation = R0
      offset = 1152
      name = "frame/gpio[18]"
    )
    (inst
      orientation = R0
      offset = 1410
      name = "frame/gpio[36]"
    )
    (inst
      orientation = R0
      offset = 1667
      name = "clamp_n6_vssio"
      cell = "sky130_ef_io__vssio_hvc_clamped_pad"
    )
    (inst
      orientation = R0
      offset = 1919
      name = "frame/gpio[37]"
    )
    (inst
      orientation = R0
      offset = 2364
      name = "frame/gpio[38]"
    )
    (inst
      orientation = R0
      offset = 2621
      name = "frame/gpio[34]"
    )
    (inst
      orientation = R0
      offset = 2878
      name = "clamp_n10_vssa"
      cell = "sky130_ef_io__vssa_hvc_clamped_pad"
    )
    (inst
      orientation = R0
      offset = 3130
      name = "frame/gpio[35]"
    )
  )
  (right
    (locals
      ring_number = 1
    )
    (inst
      orientation = R270
      offset = 500
      name = "frame/gpio[19]"
    )
    (inst
      orientation = R270
      offset = 726
      name = "frame/gpio[20]"
    )
    (inst
      orientation = R270
      offset = 951
      name = "frame/gpio[21]"
    )
    (inst
      orientation = R270
      offset = 1177
      name = "frame/gpio[22]"
    )
    (inst
      orientation = R270
      offset = 1402
      name = "frame/gpio[23]"
    )
    (inst
      orientation = R270
      offset = 1627
      name = "frame/gpio[24]"
    )
    (inst
      orientation = R270
      offset = 1853
      name = "frame/gpio[25]"
    )
    (inst
      orientation = R270
      offset = 2078
      name = "clamp_e13_vssa"
      cell = "sky130_ef_io__vssa_hvc_clamped_pad"
    )
    (inst
      orientation = R270
      offset = 2299
      name = "clamp_e12_vssd"
      cell = "sky130_ef_io__vssd_lvc_clamped3_pad"
    )
    (inst
      orientation = R270
      offset = 2519
      name = "clamp_e11_vdda"
      cell = "sky130_ef_io__vdda_hvc_clamped_pad"
    )
    (inst
      orientation = R270
      offset = 2739
      name = "frame/gpio[26]"
    )
    (inst
      orientation = R270
      offset = 2965
      name = "frame/gpio[27]"
    )
    (inst
      orientation = R270
      offset = 3190
      name = "frame/gpio[28]"
    )
    (inst
      orientation = R270
      offset = 3416
      name = "frame/gpio[29]"
    )
    (inst
      orientation = R270
      offset = 3641
      name = "frame/gpio[30]"
    )
    (inst
      orientation = R270
      offset = 3871
      name = "frame/gpio[31]"
    )
    (inst
      orientation = R270
      offset = 4092
      name = "clamp_e4_vdda"
      cell = "sky130_ef_io__vdda_hvc_clamped_pad"
    )
    (inst
      orientation = R270
      offset = 4312
      name = "frame/gpio[32]"
    )
    (inst
      orientation = R270
      offset = 4538
      name = "clamp_e2_vccd"
      cell = "sky130_ef_io__vccd_lvc_clamped3_pad"
    )
    (inst
      orientation = R270
      offset = 4758
      name = "frame/gpio[33]"
    )
    (inst
      orientation = R270
      name = "IO_FILLER_MANUAL_E_1"
      offset = 4518
      cell = "sky130_ef_io__com_bus_slice_20um"
    )
    (inst
      orientation = R270
      name = "IO_FILLER_MANUAL_E_2"
      offset = 2279
      cell = "sky130_ef_io__com_bus_slice_20um"
    )
  )
  (bottom
    (locals
      ring_number = 1
    )
    (inst
      orientation = R180
      offset = 394
      name = "clamp_s1_vssa"
      cell = "sky130_ef_io__vssa_hvc_clamped_pad"
    )
    (inst
      orientation = R180
      offset = 663
      name = "frame/reset_cell"
    )
    (inst
      orientation = R180
      offset = 932
      name = "frame/gpio[0]"
    )
    (inst
      orientation = R180
      offset = 1206
      name = "clamp_s4_vssd"
      cell = "sky130_ef_io__vssd_lvc_clamped_pad"
    )
    (inst
      orientation = R180
      offset = 1475
      name = "frame/gpio[39]"
    )
    (inst
      orientation = R180
      offset = 1749
      name = "frame/gpio[40]"
    )
    (inst
      orientation = R180
      offset = 2023
      name = "frame/gpio[41]"
    )
    (inst
      orientation = R180
      offset = 2297
      name = "frame/gpio[42]"
    )
    (inst
      orientation = R180
      offset = 2571
      name = "frame/gpio[43]"
    )
    (inst
      orientation = R180
      offset = 2845
      name = "clamp_s10_vssio"
      cell = "sky130_ef_io__vssio_hvc_clamped_pad"
    )
    (inst
      orientation = R180
      offset = 3114
      name = "clamp_s11_vdda"
      cell = "sky130_ef_io__vdda_hvc_clamped_pad"
    )
    (inst
      orientation = R180
      name = "IO_FILLER_RESET_TAP"
      offset = 738
      cell = "sky130_ef_io__com_bus_slice_20um"
    )
    (inst
      orientation = R180
      name = "IO_FILLER_MANUAL_S_2"
      offset = 1186
      cell = "sky130_ef_io__com_bus_slice_20um"
    )
    (inst
      orientation = R180
      name = "IO_FILLER_MANUAL_S_3"
      offset = 3264
      cell = "sky130_ef_io__com_bus_slice_20um"
    )
  )
  (left
    (locals
      ring_number = 1
    )
    (inst
      orientation = R90
      offset = 340
      name = "clamp_w22_vccd"
      cell = "sky130_ef_io__vccd_lvc_clamped_pad"
    )
    (inst
      orientation = R90
      offset = 551
      name = "clamp_w21_vddio"
      cell = "sky130_ef_io__vddio_hvc_clamped_pad"
    )
    (inst
      orientation = R90
      offset = 908
      name = "frame/gpio[14]"
    )
    (inst
      orientation = R90
      offset = 1124
      name = "frame/gpio[13]"
    )
    (inst
      orientation = R90
      offset = 1340
      name = "frame/gpio[12]"
    )
    (inst
      orientation = R90
      offset = 1556
      name = "frame/gpio[11]"
    )
    (inst
      orientation = R90
      offset = 1772
      name = "frame/gpio[10]"
    )
    (inst
      orientation = R90
      offset = 1988
      name = "frame/gpio[9]"
    )
    (inst
      orientation = R90
      offset = 2204
      name = "clamp_w13_vssd"
      cell = "sky130_ef_io__vssd_lvc_clamped3_pad"
    )
    (inst
      orientation = R90
      offset = 2415
      name = "clamp_w12_vdda"
      cell = "sky130_ef_io__vdda_hvc_clamped_pad"
    )
    (inst
      orientation = R90
      offset = 2626
      name = "frame/gpio[8]"
    )
    (inst
      orientation = R90
      offset = 2842
      name = "frame/gpio[7]"
    )
    (inst
      orientation = R90
      offset = 3058
      name = "frame/gpio[6]"
    )
    (inst
      orientation = R90
      offset = 3274
      name = "frame/gpio[5]"
    )
    (inst
      orientation = R90
      offset = 3490
      name = "frame/gpio[4]"
    )
    (inst
      orientation = R90
      offset = 3706
      name = "frame/gpio[3]"
    )
    (inst
      orientation = R90
      offset = 3922
      name = "frame/gpio[2]"
    )
    (inst
      orientation = R90
      offset = 4138
      name = "clamp_w4_vssa"
      cell = "sky130_ef_io__vssa_hvc_clamped_pad"
    )
    (inst
      orientation = R90
      offset = 4349
      name = "clamp_w3_vddio"
      cell = "sky130_ef_io__vddio_hvc_clamped_pad"
    )
    (inst
      orientation = R90
      offset = 4560
      name = "clamp_w2_vccd"
      cell = "sky130_ef_io__vccd_lvc_clamped3_pad"
    )
    (inst
      orientation = R90
      offset = 4771
      name = "frame/gpio[1]"
    )
    (inst
      orientation = R90
      name = "IO_FILLER_MANUAL_W_1"
      offset = 415
      cell = "sky130_ef_io__com_bus_slice_20um"
    )
    (inst
      orientation = R90
      name = "IO_FILLER_MANUAL_W_2"
      offset = 2279
      cell = "sky130_ef_io__com_bus_slice_20um"
    )
    (inst
      orientation = R90
      name = "IO_FILLER_MANUAL_W_3"
      offset = 4635
      cell = "sky130_ef_io__com_bus_slice_20um"
    )
  )
)
