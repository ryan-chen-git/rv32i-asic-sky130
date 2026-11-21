
`timescale 1ns/1ps

module gl_supply_ramp (output wire vddio);
  logic v = 1'b0;
  initial #5 v = 1'b1;
  assign vddio = v;
endmodule

module gl_supply_tie_io (
  output wire VDDIO, VDDIO_Q, VDDA, VCCD, VSWITCH, VCCHIB,
  output wire VSSA, VSSD, VSSIO_Q, VSSIO
);
  wire vddio;
  gl_supply_ramp ramp (.vddio(vddio));
  assign {VDDIO, VDDIO_Q, VSWITCH}    = {3{vddio}};
  assign {VDDA, VCCD, VCCHIB}         = 3'b111;
  assign {VSSA, VSSD, VSSIO_Q, VSSIO} = 4'b0000;
endmodule

module gl_supply_tie_ls (output wire VPWR, VPB, LVPWR, VGND, VNB);
  wire vddio;
  gl_supply_ramp ramp (.vddio(vddio));
  assign {VPWR, VPB} = {2{vddio}};
  assign LVPWR       = 1'b1;
  assign {VGND, VNB} = 2'b00;
endmodule

module gl_supply_tie_por (output wire vdd3v3, vdd1v8, vss3v3, vss1v8);
  wire vddio;
  gl_supply_ramp ramp (.vddio(vddio));
  assign vdd3v3           = vddio;
  assign vdd1v8           = 1'b1;
  assign {vss3v3, vss1v8} = 2'b00;
endmodule

bind sky130_ef_io__gpiov2_pad_wrapped gl_supply_tie_io gl_supply (
  .VDDIO(VDDIO), .VDDIO_Q(VDDIO_Q), .VDDA(VDDA), .VCCD(VCCD), .VSWITCH(VSWITCH),
  .VCCHIB(VCCHIB), .VSSA(VSSA), .VSSD(VSSD), .VSSIO_Q(VSSIO_Q), .VSSIO(VSSIO));

bind sky130_fd_io__top_xres4v2 gl_supply_tie_io gl_supply (
  .VDDIO(VDDIO), .VDDIO_Q(VDDIO_Q), .VDDA(VDDA), .VCCD(VCCD), .VSWITCH(VSWITCH),
  .VCCHIB(VCCHIB), .VSSA(VSSA), .VSSD(VSSD), .VSSIO_Q(VSSIO_Q), .VSSIO(VSSIO));

bind sky130_fd_sc_hvl__lsbufhv2lv_1 gl_supply_tie_ls gl_supply (
  .VPWR(VPWR), .VPB(VPB), .LVPWR(LVPWR), .VGND(VGND), .VNB(VNB));

bind simple_por gl_supply_tie_por gl_supply (
  .vdd3v3(vdd3v3), .vdd1v8(vdd1v8), .vss3v3(vss3v3), .vss1v8(vss1v8));
