`default_nettype none

import const_pkg::*;

module Riscv151 (
  input  logic        clk,
  input  logic        reset,

  // Memory system ports
  output logic [31:0] dcache_addr,  // address for load/store in data RAM (Memory151)
  output logic [31:0] icache_addr,  // address for instruction fetch from instruction RAM (Memory151)
  output logic [3:0]  dcache_we,    // mask allows writes to data RAM (Memory151)
  output logic        dcache_re,    // allow reads to data RAM (Memory151)
  output logic        icache_re,    // allow reads to instruction RAM (Memory151)
  output logic [31:0] dcache_din,   // data to store into data RAM after shifting (Memory151)
  input  logic [31:0] dcache_dout,  // data received from data RAM before byte select and sign extension (Memory151)
  input  logic [31:0] icache_dout,  // instruction received from instruction RAM (Memory151)
  input  logic        stall,        // flag to stall if needed (currently no stalls required)
  output logic [31:0] csr           // output of tohost CSR (0x51E) for testbench
);


//assertions, might need to change depend on names defined in CPU(opcode funct3 wb_data regs)

assert property (@(posedge clk) reset ==1 |=> icache_addr == PC_RESET);
assert property (@(posedge clk) opcode == OPC_STORE && funct3 == FNC_SB |-> $countones(dcache_we) == 1);
assert property (@(posedge clk) opcode == OPC_STORE && funct3 == FNC_SH |-> $countones(dcache_we) == 2);
assert property (@(posedge clk) opcode == OPC_STORE && funct3 == FNC_SW |-> $countones(dcache_we) == 4);

assert property (@(posedge clk) opcode == OPC_LOAD && funct3 == FNC_LB |-> (wb_data[31:8]==24'h0 ||wb_data[31:8]==24'hFFFFFF));
assert property (@(posedge clk) opcode == OPC_LOAD && funct3 == FNC_LH |-> (wb_data[31:16]==16'h0 ||wb_data[31:16]==16'hFFFF));
assert property (@(posedge clk) regs[0] == 32'h0);


  // Implement your core here, then delete this comment

  // -------------------- FETCH STAGE --------------------
  // pc_sel values (driven by decoder)
  localparam logic [1:0] PC_SEL_PLUS4   = 2'd0;
  localparam logic [1:0] PC_SEL_BR_JMP  = 2'd1;
  localparam logic [1:0] PC_SEL_JALR    = 2'd2;
  localparam logic [1:0] PC_SEL_RST     = 2'd3;

  logic [1:0]  pc_sel;         // from decoder
  logic [31:0] pc_next;        // pc_sel mux output, goes to PC register and Instruction Mem
  logic [31:0] pc;             // PC register, PC of the instruction in D/X
  logic [31:0] pc_plus4;       // pc + 4
  logic [31:0] br_jmp_target;  // from Branch & Jump TargGen (D/X)
  logic [31:0] alu_out;        // ALU output, used as the jalr target (D/X)
  logic [31:0] ir;             // instruction from Instruction Mem

  assign pc_plus4 = pc + 32'd4;

  // pc_sel mux
  always_comb begin
    case (pc_sel)
      PC_SEL_BR_JMP: pc_next = br_jmp_target;
      PC_SEL_JALR:   pc_next = {alu_out[31:1], 1'b0};  // jalr clears bit 0
      PC_SEL_RST:    pc_next = PC_RESET;
      default:       pc_next = pc_plus4;
    endcase
  end

  // PC register
  always_ff @(posedge clk) begin
    pc <= pc_next;
  end

  // Instruction Mem
  assign icache_addr = pc_next;
  assign icache_re   = 1'b1;   // always read, no stalls in ckpt 2
  // assign ir       = icache_dout; 
  // part of the next stage, so I commented out, but I left it here for IMEM completeness

  // -------------------- DECODE/EXECUTE STAGE --------------------
  // mux select values (driven by decoder) aka control signals
  localparam logic [2:0] IMM_I = 3'd0, IMM_S = 3'd1, IMM_B = 3'd2,              // ImmSel
                         IMM_U = 3'd3, IMM_J = 3'd4, IMM_Z = 3'd5;
  localparam logic [1:0] OP1_RS1 = 2'd0, OP1_PC = 2'd1, OP1_BYPASS = 2'd2;      // Op1Sel
  localparam logic       RS2_RF  = 1'b0, RS2_BYPASS = 1'b1;                     // RS2Sel
  localparam logic       OP2_RS2 = 1'b0, OP2_IMM    = 1'b1;                     // Op2Sel
  localparam logic [1:0] WB_ALU  = 2'd0, WB_PC4 = 2'd1, WB_MEM = 2'd2;          // wb_sel
  localparam logic [1:0] ST_NONE = 2'd0, ST_B = 2'd1, ST_H = 2'd2, ST_W = 2'd3; // st_type

  assign ir     = icache_dout;
  assign opcode = ir[6:0];
  assign funct3 = ir[14:12];
  assign rd     = ir[11:7];
  assign rs1    = ir[19:15];
  assign rs2    = ir[24:20];

endmodule
