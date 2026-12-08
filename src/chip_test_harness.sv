`default_nettype none

import const_pkg::*;
import mem_link_pkg::*;

module chipTestHarness;

  logic clk     = 1'b0;
  logic reset_n = 1'b0;
  logic power_on = 1'b0;

  always #(`CLOCK_PERIOD*0.5) clk = ~clk;

  supply1 VDD, VDDA;
  supply0 VSS;
  wire    VDDIO = power_on;

  tri  [43:0] pad;
  tri         reset_pad;

  chip_top dut (
    .pad      (pad),
    .reset_pad(reset_pad)
`ifdef USE_POWER_PINS
`ifndef GATE_LEVEL
    ,
    .VDD(VDD), .VSS(VSS), .VDDA(VDDA), .VDDIO(VDDIO)
`endif
`endif
  );

  logic [LINK_W-1:0] rx_data, tx_data;
  logic              rx_valid, tx_valid, tx_ready;
  logic              host_reset;
  logic              verbose = 1'b0;
  logic [31:0]       exit;

  assign pad[0]     = clk;
  assign pad[16:1]  = rx_data;
  assign pad[17]    = rx_valid;
  assign pad[18]    = tx_ready;
  assign tx_data    = pad[34:19];
  assign tx_valid   = pad[35];
  assign reset_pad  = reset_n;
  assign host_reset = !reset_n;

  mem_link_host mem (
    .clk     (clk),
    .reset   (host_reset),
    .verbose (verbose),
    .tx_data (tx_data),
    .tx_valid(tx_valid),
    .tx_ready(tx_ready),
    .rx_data (rx_data),
    .rx_valid(rx_valid),
    .csr     (exit)
  );

  logic [63:0]   max_cycles  = 64'd0;
  logic [63:0]   trace_count = 64'd0;
  logic [1023:0] loadmem     = 1024'd0;
  logic [1023:0] fsdbfile    = 1024'd0;
  integer        stderr      = 32'h80000002;

  initial begin
    if (!$value$plusargs("max-cycles=%d", max_cycles)) max_cycles = 64'd0;
    if (!$value$plusargs("loadmem=%s", loadmem)) loadmem = 1024'd0;
    verbose = ($test$plusargs("verbose") != 0);

    if (loadmem) begin
      #0.1 $readmemh(loadmem, mem.ram);
    end

    if ($value$plusargs("fsdbfile=%s", fsdbfile)) begin
      $fsdbDumpfile(fsdbfile);
      $fsdbDumpvars;
      $fsdbDumpMDA(0, chipTestHarness.dut);
    end

    #5 power_on = 1'b1;
    #600;
`ifndef GATE_LEVEL
    if (dut.frame.porb_h !== 1'b1)
      $fatal(1, "Power-on reset did not release; check IO models, defines and supplies");
`endif
    repeat (5) @(negedge clk);
    reset_n = 1'b1;
  end

  always @(negedge clk) begin
    if (reset_n) begin
      if ((exit > 32'd1) && (trace_count > 64'd1)) begin
        $fdisplay(stderr, "*** FAILED *** (tohost = %d) after %0d simulation cycles", exit, trace_count);
        $finish;
      end else if ((max_cycles > 0) && (trace_count > max_cycles)) begin
        $fdisplay(stderr, "*** FAILED *** (timeout) after %0d simulation cycles", trace_count);
        $finish;
      end else if (exit == 32'd1) begin
        $fdisplay(stderr, "*** PASSED *** () after %0d simulation cycles", trace_count);
        $finish;
      end
    end
  end

  always @(posedge clk) begin
    if (reset_n) trace_count <= trace_count + 64'd1;
  end

endmodule
