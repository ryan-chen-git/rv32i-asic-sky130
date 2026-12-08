`default_nettype none

import const_pkg::*;

module CacheCov #(
  parameter int unsigned CPU_WIDTH      = CPU_INST_BITS,
  parameter int unsigned WORD_ADDR_BITS = CPU_ADDR_BITS - $clog2(CPU_INST_BITS/8)
) (
  input logic                         clk,
  input logic                         reset,

  input logic                         cpu_req_valid,
  input logic                         cpu_req_ready,
  input logic [WORD_ADDR_BITS-1:0]    cpu_req_addr,
  input logic [CPU_WIDTH-1:0]         cpu_req_data,
  input logic [3:0]                   cpu_req_write,

  input logic                         mem_req_valid,
  input logic                         mem_req_ready,
  input logic                         mem_req_rw,
  input logic                         mem_req_data_valid,
  input logic                         mem_req_data_ready,
  input logic                         mem_resp_valid
);

  //====================
  // Covergroups
  //====================
  // Type of each request the cache accepts
  covergroup cg_cpu_req @(posedge clk iff (!reset && cpu_req_valid && cpu_req_ready));
    cp_write: coverpoint cpu_req_write {
      bins read          = {4'b0000};
      bins byte_write[]  = {4'b0001, 4'b0010, 4'b0100, 4'b1000};
      bins half_write[]  = {4'b0011, 4'b1100};
      bins word_write    = {4'b1111};
    }
  endgroup

  // TODO: Delete this and add your own covergroups here.


  cg_cpu_req cg_cpu_req_i = new();
  // TODO: Delete this and instantiate your new covergroup(s) here.


endmodule

bind cache CacheCov #(
  .CPU_WIDTH     (CPU_WIDTH),
  .WORD_ADDR_BITS(WORD_ADDR_BITS)
) CacheCov_i (
  .clk               (clk),
  .reset             (reset),
  .cpu_req_valid     (cpu_req_valid),
  .cpu_req_ready     (cpu_req_ready),
  .cpu_req_addr      (cpu_req_addr),
  .cpu_req_data      (cpu_req_data),
  .cpu_req_write     (cpu_req_write),
  .mem_req_valid     (mem_req_valid),
  .mem_req_ready     (mem_req_ready),
  .mem_req_rw        (mem_req_rw),
  .mem_req_data_valid(mem_req_data_valid),
  .mem_req_data_ready(mem_req_data_ready),
  .mem_resp_valid    (mem_resp_valid)
);

`default_nettype wire