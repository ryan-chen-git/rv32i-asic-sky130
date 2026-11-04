`default_nettype none

import const_pkg::*;

module Riscv151 (
  input  logic        clk,
  input  logic        reset,

  // Memory system ports
  output logic [31:0] dcache_addr,
  output logic [31:0] icache_addr,
  output logic [3:0]  dcache_we,
  output logic        dcache_re,
  output logic        icache_re,
  output logic [31:0] dcache_din,
  input  logic [31:0] dcache_dout,
  input  logic [31:0] icache_dout,
  input  logic        stall,
  output logic [31:0] csr
);


//assertions, might need to change depend on names defined in CPU(opcode funct3 wb_data regs)

assert property (@(posedge clk)reset ==1 |=> icache_addr == PC_RESET);
assert property (@(posedge clk) opcode == OPC_STORE && funct3 == FNC_SB |-> $countones(dcache_we) == 1);
assert property (@(posedge clk) opcode == OPC_STORE && funct3 == FNC_SH |-> $countones(dcache_we) == 2);
assert property (@(posedge clk) opcode == OPC_STORE && funct3 == FNC_SW |-> $countones(dcache_we) == 4);

assert property (@(posedge clk) opcode == OPC_LOAD && funct3 == FNC_LB |-> (wb_data[31:8]==24'h0 ||wb_data[31:8]==24'hFFFFFF));
assert property (@(posedge clk) opcode == OPC_LOAD && funct3 == FNC_LH |-> (wb_data[31:16]==16'h0 ||wb_data[31:16]==16'hFFFF));
assert property (@(posedge clk) regs[0] == 32'h0);


  // Implement your core here, then delete this comment

endmodule
  // Implement your core here, then delete this comment

endmodule
