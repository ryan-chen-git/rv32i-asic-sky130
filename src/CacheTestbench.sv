`timescale 1ns / 1ps
`default_nettype none

import const_pkg::*;

module CacheTestbench;

  localparam int unsigned CPU_WIDTH      = CPU_DATA_BITS;
  localparam int unsigned WORD_ADDR_BITS = CPU_ADDR_BITS - $clog2(CPU_DATA_BITS/8);
  localparam int unsigned TIMEOUT_CYCLES = 100000;

  logic clk = 1'b0;
  always #(`CLOCK_PERIOD*0.5) clk = ~clk;

  logic reset;

  logic                         cpu_req_valid;
  logic                         cpu_req_ready;
  logic [WORD_ADDR_BITS-1:0]    cpu_req_addr;
  logic [CPU_WIDTH-1:0]         cpu_req_data;
  logic [3:0]                   cpu_req_write;
  logic                         cpu_resp_valid;
  logic [CPU_WIDTH-1:0]         cpu_resp_data;

  logic                         mem_req_valid;
  logic                         mem_req_ready;
  logic [MEM_ADDR_BITS-1:0]     mem_req_addr;
  logic                         mem_req_rw;
  logic                         mem_req_data_valid;
  logic                         mem_req_data_ready;
  logic [MEM_DATA_BITS-1:0]     mem_req_data_bits;
  logic [(MEM_DATA_BITS/8)-1:0] mem_req_data_mask;
  logic                         mem_resp_valid;
  logic [MEM_DATA_BITS-1:0]     mem_resp_data;

  cache dut (
    .clk               (clk),
    .reset             (reset),
    .cpu_req_valid     (cpu_req_valid),
    .cpu_req_ready     (cpu_req_ready),
    .cpu_req_addr      (cpu_req_addr),
    .cpu_req_data      (cpu_req_data),
    .cpu_req_write     (cpu_req_write),
    .cpu_resp_valid    (cpu_resp_valid),
    .cpu_resp_data     (cpu_resp_data),
    .mem_req_valid     (mem_req_valid),
    .mem_req_ready     (mem_req_ready),
    .mem_req_addr      (mem_req_addr),
    .mem_req_rw        (mem_req_rw),
    .mem_req_data_valid(mem_req_data_valid),
    .mem_req_data_ready(mem_req_data_ready),
    .mem_req_data_bits (mem_req_data_bits),
    .mem_req_data_mask (mem_req_data_mask),
    .mem_resp_valid    (mem_resp_valid),
    .mem_resp_data     (mem_resp_data)
  );

  // Main memory
  ExtMemModel mem (
    .clk               (clk),
    .reset             (reset),
    .mem_req_valid     (mem_req_valid),
    .mem_req_ready     (mem_req_ready),
    .mem_req_rw        (mem_req_rw),
    .mem_req_addr      (mem_req_addr),
    .mem_req_tag       ('0),
    .mem_req_data_valid(mem_req_data_valid),
    .mem_req_data_ready(mem_req_data_ready),
    .mem_req_data_bits (mem_req_data_bits),
    .mem_req_data_mask (mem_req_data_mask),
    .mem_resp_valid    (mem_resp_valid),
    .mem_resp_data     (mem_resp_data),
    .mem_resp_tag      ()
  );

  //--------------------------------------------------------------------
  // Reference model
  //--------------------------------------------------------------------
  // What the CPU should read back from each word address, same size as ExtMemModel's RAM
  logic [CPU_WIDTH-1:0] ref_mem [0:2**23-1];

  //--------------------------------------------------------------------
  // CPU requests
  //--------------------------------------------------------------------
  int errors = 0;

  // Hold a request until the cache accepts it
  task cpu_send(input logic [WORD_ADDR_BITS-1:0] addr,
                input logic [CPU_WIDTH-1:0]      data,
                input logic [3:0]                write);
    @(negedge clk);
    cpu_req_valid = 1'b1;
    cpu_req_addr  = addr;
    cpu_req_data  = data;
    cpu_req_write = write;
    @(posedge clk);
    while (!cpu_req_ready) @(posedge clk);
    @(negedge clk);
    cpu_req_valid = 1'b0;
    cpu_req_write = 4'b0000;
  endtask

  task cpu_write(input logic [WORD_ADDR_BITS-1:0] addr,
                 input logic [CPU_WIDTH-1:0]      data,
                 input logic [3:0]                mask);
    logic [CPU_WIDTH-1:0] wmask;
    wmask = {{8{mask[3]}}, {8{mask[2]}}, {8{mask[1]}}, {8{mask[0]}}};
    cpu_send(addr, data, mask);
    ref_mem[addr[22:0]] = (ref_mem[addr[22:0]] & ~wmask) | (data & wmask);
  endtask

  task cpu_read(input logic [WORD_ADDR_BITS-1:0] addr);
    cpu_send(addr, '0, 4'b0000);
    @(posedge clk);
    while (!cpu_req_ready) @(posedge clk);
    if (cpu_resp_data !== ref_mem[addr[22:0]]) begin
      $display("FAIL: read of word address 0x%h returned 0x%h, expected 0x%h",
               addr, cpu_resp_data, ref_mem[addr[22:0]]);
      errors++;
    end
  endtask

  //--------------------------------------------------------------------
  // Tests
  //--------------------------------------------------------------------
  logic [1023:0] fsdbfile = 1024'd0;

  initial begin
    if ($value$plusargs("fsdbfile=%s", fsdbfile)) begin
      $fsdbDumpfile(fsdbfile);
      $fsdbDumpvars;
    end

    // Main memory starts out all zeros
    for (int i = 0; i < 2**23; i++) begin
      ref_mem[i] = '0;
    end

    cpu_req_valid = 1'b0;
    cpu_req_addr  = '0;
    cpu_req_data  = '0;
    cpu_req_write = 4'b0000;

    reset = 1'b1;
    repeat (5) @(negedge clk);
    reset = 1'b0;

    // Example: read miss, write hit, then read back the written word
    cpu_read (30'h0000_0100);
    cpu_write(30'h0000_0100, 32'hDEAD_BEEF, 4'b1111);
    cpu_read (30'h0000_0100);

    // TODO: Add more tests.
    cpu_read (30'h0000_0500);
    cpu_read (30'h0000_0100);

    cpu_write (30'h0000_0201, 32'h4380_4302, 4'b1111);
    cpu_read (30'h0000_0601);

    cpu_write (30'h0000_0201, 32'h4380_4369, 4'b1100);
    cpu_read (30'h0000_0201);
    cpu_write (30'h0000_0201, 32'h4380_9202, 4'b0110);
    cpu_read (30'h0000_0201);
    cpu_write (30'h0000_0201, 32'h4390_4312, 4'b0001);
    cpu_read (30'h0000_0201);
    cpu_write (30'h0000_0201, 32'h4480_4392, 4'b1001);
    cpu_read (30'h0000_0201);

    cpu_write (30'h0000_0201, 32'h5283_4359, 4'b0011);
    cpu_read (30'h0000_0201);
    cpu_write (30'h0000_0201, 32'h4B80_A202, 4'b0010);
    cpu_read (30'h0000_0201);
    cpu_write (30'h0000_0201, 32'h1390_4390, 4'b0100);
    cpu_read (30'h0000_0201);
    cpu_write (30'h0000_0201, 32'h4310_5322, 4'b1000);
    cpu_read (30'h0000_0201);
    
    for (int k=0; k<64; k++) begin
      cpu_write(k*16,32'hA000_0000+k,4'b1111);
    end
    for (int k=0; k<64; k++) begin
      cpu_read(k*16);
    end
//eviction
    for (int k=0; k<64; k++) begin
      cpu_write(k*16+ 'h400,32'hB000_0000+k,4'b1111);
    end
    for (int k=0; k<64; k++) begin
      cpu_read(k*16);
    end



    if (errors == 0) begin
      $display("PASSED: all cache tests");
    end else begin
      $display("FAILED: %0d errors", errors);
    end
    $finish;
  end

  int unsigned cycle_count = 0;
  always @(posedge clk) begin
    cycle_count <= cycle_count + 1;
    if (cycle_count >= TIMEOUT_CYCLES) begin
      $fatal(1, "TIMEOUT after %0d cycles", TIMEOUT_CYCLES);
    end
  end

endmodule

`default_nettype wire