module padframe #(
  parameter [43:0] INPUT_MASK  = (44'b1 << 27) - 1,
  parameter [43:0] OUTPUT_MASK = ((44'b1 << 14) - 1) << 27,
  parameter [43:0] BIDIR_MASK  = 44'b0
) (
  inout wire [43:0] pad,
  inout wire reset_pad,
`ifdef USE_POWER_PINS
  inout wire VDD, VSS, VDDA, VDDIO,
`endif
  input wire [43:0] io_out, io_oeb,
  output wire [43:0] io_in,
  output wire reset_in
);
  wire [43:0] tie_hi, tie_lo;
  wire [131:0] drive_mode;
  wire amux_a, amux_b, porb_h;
  wire reset_hi, reset_lo, reset_pullup, reset_h_n, reset_l_n;
  for (genvar i = 0; i < 44; i = i + 1) begin : modes
    assign drive_mode[3*i +: 3] = (OUTPUT_MASK[i] | BIDIR_MASK[i]) ? 3'b110 :
                                 INPUT_MASK[i] ? 3'b001 : 3'b000;
  end
  sky130_ef_io__gpiov2_pad_wrapped gpio [43:0] (
    .PAD(pad), .IN(io_in), .OUT(io_out & (OUTPUT_MASK | BIDIR_MASK)),
    .OE_N(io_oeb | ~(OUTPUT_MASK | BIDIR_MASK)),
    .DM(drive_mode), .INP_DIS(~(INPUT_MASK | BIDIR_MASK)),
    .IB_MODE_SEL(1'b0), .VTRIP_SEL(1'b0), .SLOW(1'b0),
    .HLD_OVR(1'b0), .ENABLE_VDDIO(1'b1),
    .ANALOG_EN(1'b0), .ANALOG_SEL(1'b0), .ANALOG_POL(1'b0),
    .TIE_HI_ESD(tie_hi), .TIE_LO_ESD(tie_lo),
    .ENABLE_H(porb_h), .HLD_H_N(tie_hi),
    .ENABLE_INP_H(tie_lo), .ENABLE_VDDA_H(tie_lo), .ENABLE_VSWITCH_H(tie_lo),
`ifdef USE_POWER_PINS
    .VCCD(VDD), .VCCHIB(VDD), .VDDA(VDDA),
    .VDDIO(VDDIO), .VDDIO_Q(VDDIO), .VSWITCH(VDDIO),
    .VSSD(VSS), .VSSA(VSS), .VSSIO(VSS), .VSSIO_Q(VSS),
`endif
    .IN_H(), .PAD_A_NOESD_H(), .PAD_A_ESD_0_H(), .PAD_A_ESD_1_H(),
    .AMUXBUS_A(amux_a), .AMUXBUS_B(amux_b)
  );
  sky130_fd_io__top_xres4v2 reset_cell (
    .PAD(reset_pad), .XRES_H_N(reset_h_n), .ENABLE_H(porb_h),
    .ENABLE_VDDIO(1'b1), .TIE_HI_ESD(reset_hi), .TIE_LO_ESD(reset_lo),
    .DISABLE_PULLUP_H(reset_lo), .EN_VDDIO_SIG_H(reset_lo),
    .INP_SEL_H(reset_lo), .FILT_IN_H(reset_lo), .PULLUP_H(reset_lo),
    .PAD_A_ESD_H(reset_pullup), .TIE_WEAK_HI_H(reset_pullup),
`ifdef USE_POWER_PINS
    .VCCD(VDD), .VCCHIB(VDD), .VDDA(VDDA),
    .VDDIO(VDDIO), .VDDIO_Q(VDDIO), .VSWITCH(VDDIO),
    .VSSD(VSS), .VSSA(VSS), .VSSIO(VSS), .VSSIO_Q(VSS),
`endif
    .AMUXBUS_A(amux_a), .AMUXBUS_B(amux_b)
  );
  sky130_fd_sc_hvl__lsbufhv2lv_1 reset_level_shifter (
`ifdef USE_POWER_PINS
    .VPWR(VDDIO), .VPB(VDDIO), .LVPWR(VDD), .VGND(VSS), .VNB(VSS),
`endif
    .A(reset_h_n), .X(reset_l_n)
  );
  assign reset_in = ~reset_l_n;
  simple_por por (
`ifdef USE_POWER_PINS
    .vdd3v3(VDDIO), .vdd1v8(VDD), .vss3v3(VSS), .vss1v8(VSS),
`endif
    .porb_h(porb_h), .porb_l(), .por_l()
  );
endmodule
