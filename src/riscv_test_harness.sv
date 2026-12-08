// Test harness for EECS151 RISC-V Processor
`default_nettype none

import const_pkg::*;
`define INPUT_DELAY (`CLOCK_PERIOD / 5)

module rocketTestHarness;

  //-----------------------------------------------
  // Setup clocking and reset

  logic clk   = 1'b0;
  logic reset = 1'b1;
  logic r_reset;

  always #(`CLOCK_PERIOD*0.5) clk = ~clk;

  logic                        mem_req_valid, mem_req_rw, mem_req_data_valid;
  logic [MEM_TAG_BITS-1:0]     mem_req_tag;
  logic [MEM_ADDR_BITS-1:0]    mem_req_addr;
  logic [MEM_DATA_BITS-1:0]    mem_req_data_bits;
  logic                        mem_req_ready, mem_req_data_ready, mem_resp_valid;

  // Delayed inputs to DUT
  wire #`INPUT_DELAY mem_req_ready_delay      = mem_req_ready;
  wire #`INPUT_DELAY mem_req_data_ready_delay = mem_req_data_ready;
  wire #`INPUT_DELAY mem_resp_valid_delay     = mem_resp_valid;

  logic [MEM_TAG_BITS-1:0]  mem_resp_tag;
  wire [MEM_TAG_BITS-1:0] #`INPUT_DELAY mem_resp_tag_delay = mem_resp_tag;

  logic [MEM_DATA_BITS-1:0] mem_resp_data;
  wire [MEM_DATA_BITS-1:0] #`INPUT_DELAY mem_resp_data_delay = mem_resp_data;

  logic [(MEM_DATA_BITS/8)-1:0] mem_req_data_mask;
  logic [31:0]                  exit;

  //-----------------------------------------------
  // Instantiate the processor

  riscv_top dut (
    .clk                (clk),
    .reset              (r_reset),
    .mem_req_valid      (mem_req_valid),
    .mem_req_ready      (mem_req_ready_delay),
    .mem_req_rw         (mem_req_rw),
    .mem_req_addr       (mem_req_addr),
    .mem_req_tag        (mem_req_tag),
    .mem_req_data_valid (mem_req_data_valid),
    .mem_req_data_ready (mem_req_data_ready_delay),
    .mem_req_data_bits  (mem_req_data_bits),
    .mem_req_data_mask  (mem_req_data_mask),
    .mem_resp_valid     (mem_resp_valid_delay),
    .mem_resp_tag       (mem_resp_tag_delay),
    .mem_resp_data      (mem_resp_data_delay),
    .csr                (exit)
  );

  //-----------------------------------------------
  // Memory interface

  always_ff @(negedge clk) begin
    r_reset <= reset;
  end

  ExtMemModel mem (
    .clk                (clk),
    .reset              (r_reset),
    .mem_req_valid      (mem_req_valid),
    .mem_req_ready      (mem_req_ready),
    .mem_req_rw         (mem_req_rw),
    .mem_req_addr       (mem_req_addr),
    .mem_req_tag        (mem_req_tag),
    .mem_req_data_valid (mem_req_data_valid),
    .mem_req_data_ready (mem_req_data_ready),
    .mem_req_data_bits  (mem_req_data_bits),
    .mem_req_data_mask  (mem_req_data_mask),
    .mem_resp_valid     (mem_resp_valid),
    .mem_resp_data      (mem_resp_data),
    .mem_resp_tag       (mem_resp_tag)
  );

  //-----------------------------------------------
  // Start the simulation

  logic [63:0]   max_cycles     = 64'd0;
  logic [63:0]   trace_count    = 64'd0;
  logic [1023:0] loadmem        = 1024'd0;
  logic [1023:0] fsdbfile       = 1024'd0;
  logic          verbose        = 1'b0;
  integer        stderr         = 32'h80000002;

  // Read input arguments and initialize
  initial begin
    void'($value$plusargs("max-cycles=%d", max_cycles));
    void'($value$plusargs("loadmem=%s", loadmem));

    if (loadmem) begin
`ifdef no_cache_mem
      #0.1 $readmemh(loadmem, dut.mem.icache.ram);
      #0.1 $readmemh(loadmem, dut.mem.dcache.ram);
`else
      #0.1 $readmemh(loadmem, mem.ram);
`endif
    end

    verbose = ($test$plusargs("verbose") != 0);

    if ($value$plusargs("fsdbfile=%s", fsdbfile)) begin
      $fsdbDumpfile(fsdbfile);
      $fsdbDumpvars;
`ifdef no_cache_mem
      $fsdbDumpMDA(0, rocketTestHarness.dut.cpu);
`else
      $fsdbDumpMDA(0, rocketTestHarness.dut);
`endif
    end

    // Strobe reset
    repeat (5) @(negedge clk) reset <= 1'b1;
    reset <= 1'b0;
  end

  string reason = "";

  always @(negedge clk) begin
    if ((max_cycles > 0) && (trace_count > max_cycles)) begin
      reason = "timeout";
    end
    if ((exit > 32'd1) && (trace_count > 64'd1)) begin
      $sformat(reason, "tohost = %d", exit);
    end

    if (reason != "") begin
      $fdisplay(stderr, "*** FAILED *** (%0s) after %0d simulation cycles", reason, trace_count);
      $finish;
    end

    if (exit == 32'd1) begin
      $fdisplay(stderr, "*** PASSED *** (%0s) after %0d simulation cycles", reason, trace_count);
      $finish;
    end
  end

  //-----------------------------------------------
  // Tracing code

  always_ff @(posedge clk) begin
    if (verbose && mem_req_valid && mem_req_ready) begin
      $fdisplay(stderr, "MB: rw=%d addr=%x", mem_req_rw, {mem_req_addr, 4'd0});
    end
  end

  always @(posedge clk) begin
    trace_count <= trace_count + 64'd1;
  end

endmodule

`default_nettype wire