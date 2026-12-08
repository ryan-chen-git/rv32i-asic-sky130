`default_nettype none

import const_pkg::*;
import alu_op_pkg::*;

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
    if(!stall||reset) begin
      pc <= pc_next;
    end
  end

  // Instruction Mem
  assign icache_addr = stall?pc : pc_next;
  assign icache_re   = 1'b1;   // always read, no stalls in ckpt 2
  // assign ir       = icache_dout; 
  // part of the next stage, so I commented out, but I left it here for IMEM compleeness

  // -------------------- DECODE/EXECUTE STAGE --------------------
  // mux select values (driven by decoder) aka control signals
  localparam logic [2:0] IMM_I = 3'd0, IMM_S = 3'd1, IMM_B = 3'd2,              // ImmSel
                         IMM_U = 3'd3, IMM_J = 3'd4, IMM_Z = 3'd5;
  localparam logic [1:0] OP1_RS1 = 2'd0, OP1_PC = 2'd1, OP1_BYPASS = 2'd2;      // Op1Sel
  localparam logic       RS2_RF  = 1'b0, RS2_BYPASS = 1'b1;                     // RS2Sel
  localparam logic       OP2_RS2 = 1'b0, OP2_IMM    = 1'b1;                     // Op2Sel
  localparam logic [1:0] WB_ALU  = 2'd0, WB_PC4 = 2'd1, WB_MEM = 2'd2;          // wb_sel
  localparam logic [1:0] ST_NONE = 2'd0, ST_B = 2'd1, ST_H = 2'd2, ST_W = 2'd3; // st_type

  // instruction fields
  logic [6:0] opcode;
  logic [2:0] funct3;
  logic [4:0] rs1, rs2, rd;

  assign ir     = icache_dout;
  assign opcode = ir[6:0];
  assign funct3 = ir[14:12];
  assign rd     = ir[11:7];
  assign rs1    = ir[19:15];
  assign rs2    = ir[24:20];

  // control signals
  logic [2:0] imm_sel;
  logic [1:0] op1_sel;
  logic       rs2_sel;
  logic       op2_sel;
  alu_op_t    aludec_op;   // ALUdec output
  alu_op_t    alu_fun;     // what the ALU actually does (CSR can override)
  logic [1:0] wb_sel;
  logic       rf_wen, csr_wen, mem_val;
  logic [1:0] st_type;
  logic [2:0] ld_type;

  // datapath signals
  logic [31:0] regs [0:31];      // register file
  logic [31:0] rf_rs1, rf_rs2;   // reg file outputs
  logic [31:0] rs2_val;          // rs2 after the bypass mux
  logic [31:0] imm;              // output of ImmGen
  logic [31:0] op1, op2;         // ALU inputs
  logic        br_eq, br_lt, br_ltu, br_taken;
  logic [31:0] alu_wb;           // PC+4 or ALU out, goes to M/WB

  // M/WB signals used in this stage (bypass and reg file write)
  logic [31:0] wb_data;
  logic [31:0] s3_alu_out;
  logic [1:0]  s3_wb_sel;
  logic        s3_rf_wen, s3_csr_wen;
  logic [2:0]  s3_ld_type;
  logic [4:0]  s3_rd;

  // ALU decoder module
  ALUdec alu_dec (
    .opcode(opcode),
    .funct(funct3),
    .add_rshift_type(ir[30]),
    .ALUop(aludec_op)
  );

  // decoder
  always_comb begin
    // defaults, acts like a nop
    imm_sel = IMM_I;
    op1_sel = OP1_RS1;
    op2_sel = OP2_RS2;
    alu_fun = aludec_op;
    wb_sel  = WB_ALU;
    rf_wen  = 1'b0;
    csr_wen = 1'b0;
    mem_val = 1'b0;
    st_type = ST_NONE;

    case (opcode)
      OPC_ARI_RTYPE: begin
        rf_wen = 1'b1;
      end
      OPC_ARI_ITYPE: begin
        op2_sel = OP2_IMM;
        rf_wen  = 1'b1;
      end
      OPC_LOAD: begin
        op2_sel = OP2_IMM;
        wb_sel  = WB_MEM;
        mem_val = 1'b1;
        rf_wen  = 1'b1;
      end
      OPC_STORE: begin
        imm_sel = IMM_S;
        op2_sel = OP2_IMM;
        case (funct3)
          FNC_SB:  st_type = ST_B;
          FNC_SH:  st_type = ST_H;
          FNC_SW:  st_type = ST_W;
          default: st_type = ST_NONE;
        endcase
      end
      OPC_BRANCH: begin
        imm_sel = IMM_B;
      end
      OPC_JAL: begin
        imm_sel = IMM_J;
        wb_sel  = WB_PC4;
        rf_wen  = 1'b1;
      end
      OPC_JALR: begin
        op2_sel = OP2_IMM;
        wb_sel  = WB_PC4;
        rf_wen  = 1'b1;
      end
      OPC_LUI: begin
        imm_sel = IMM_U;
        op2_sel = OP2_IMM;
        rf_wen  = 1'b1;
      end
      OPC_AUIPC: begin
        imm_sel = IMM_U;
        op1_sel = OP1_PC;
        op2_sel = OP2_IMM;
        rf_wen  = 1'b1;
      end
      OPC_CSR: begin
        csr_wen = (ir[31:20] == CSR_TOHOST);
        if (funct3 == FNC_RWI) begin   // csrwi, value is the 5 bit zimm
          imm_sel = IMM_Z;
          op2_sel = OP2_IMM;
          alu_fun = ALU_COPY_B;
        end else begin                 // csrw, value is rs1
          alu_fun = ALU_COPY_A;
        end
      end
      default: ;   // unknown opcode, keep the nop defaults
    endcase

    // bypass: M/WB is writing a register this instruction reads
    if (op1_sel == OP1_RS1 && s3_rf_wen && s3_rd != 5'd0 && s3_rd == rs1)
      op1_sel = OP1_BYPASS;
    rs2_sel = (s3_rf_wen && s3_rd != 5'd0 && s3_rd == rs2) ? RS2_BYPASS : RS2_RF;

    // nothing gets written during reset
    if (reset) begin
      rf_wen  = 1'b0;
      csr_wen = 1'b0;
      mem_val = 1'b0;
      st_type = ST_NONE;
    end
  end

  assign ld_type = funct3;   // Load Extend in M/WB uses funct3

  // reg file: async read in D/X, sync write from M/WB
  assign rf_rs1 = regs[rs1];
  assign rf_rs2 = regs[rs2];

 // on reset sets all registers to 0, otherwise writes to reg file if rf_we is true and rd is not x0
  always_ff @(posedge clk) begin
    if (reset) begin
      for (int i = 0; i < 32; i++) regs[i] <= 32'd0;
    end else if (s3_rf_wen && s3_rd != 5'd0 && !stall) begin
      regs[s3_rd] <= wb_data;
    end
  end

  // ImmGen
  always_comb begin
    case (imm_sel)
      IMM_S:   imm = {{20{ir[31]}}, ir[31:25], ir[11:7]};
      IMM_B:   imm = {{19{ir[31]}}, ir[31], ir[7], ir[30:25], ir[11:8], 1'b0};
      IMM_U:   imm = {ir[31:12], 12'b0};
      IMM_J:   imm = {{11{ir[31]}}, ir[31], ir[19:12], ir[20], ir[30:21], 1'b0};
      IMM_Z:   imm = {27'b0, ir[19:15]};
      default: imm = {{20{ir[31]}}, ir[31:20]};   // IMM_I
    endcase
  end

  // RS2Sel mux
  assign rs2_val = (rs2_sel == RS2_BYPASS) ? wb_data : rf_rs2;

  // Op1Sel mux
  always_comb begin
    case (op1_sel)
      OP1_PC:     op1 = pc;
      OP1_BYPASS: op1 = wb_data;
      default:    op1 = rf_rs1;   // OP1_RS1
    endcase
  end

  // Op2Sel mux
  assign op2 = (op2_sel == OP2_IMM) ? imm : rs2_val;

  // Branch Comp (rs1 and rs2 after bypass)
  assign br_eq  = (op1 == rs2_val);
  assign br_lt  = ($signed(op1) < $signed(rs2_val));
  assign br_ltu = (op1 < rs2_val);

  
  always_comb begin
    case (funct3)
      FNC_BEQ:  br_taken = br_eq;
      FNC_BNE:  br_taken = ~br_eq;
      FNC_BLT:  br_taken = br_lt;
      FNC_BGE:  br_taken = ~br_lt;
      FNC_BLTU: br_taken = br_ltu;
      FNC_BGEU: br_taken = ~br_ltu;
      default:  br_taken = 1'b0;
    endcase
  end

  // pc_sel (own block so it doesn't loop through br_taken)
  always_comb begin
    if (reset)                                 pc_sel = PC_SEL_RST;
    else if (opcode == OPC_JAL)                pc_sel = PC_SEL_BR_JMP;
    else if (opcode == OPC_BRANCH && br_taken) pc_sel = PC_SEL_BR_JMP;
    else if (opcode == OPC_JALR)               pc_sel = PC_SEL_JALR;
    else                                       pc_sel = PC_SEL_PLUS4;
  end

  // ALU
  ALU alu (
    .A(op1),
    .B(op2),
    .ALUop(alu_fun),
    .Out(alu_out)
  );

  // Branch & Jump TargGen
  assign br_jmp_target = pc + imm;

  // PC+4 vs ALU mux (jal/jalr write the return address)
  assign alu_wb = (wb_sel == WB_PC4) ? pc_plus4 : alu_out;

  // Data Mem address and read enable
  assign dcache_addr = alu_out;
  assign dcache_re   = mem_val&&!stall;

  // Store Align: move the data and the mask to the right byte lanes
  always_comb begin
    dcache_din = rs2_val << {alu_out[1:0], 3'b000};
    if(stall)dcache_we =4'b0000;
    else case (st_type)
      ST_B:    dcache_we = 4'b0001 << alu_out[1:0];
      ST_H:    dcache_we = 4'b0011 << alu_out[1:0];
      ST_W:    dcache_we = 4'b1111;
      default: dcache_we = 4'b0000;
    endcase
  end

  // D/X -> M/WB registers (ALU OUT and Ctrl)
  always_ff @(posedge clk) begin
    if(reset||!stall) begin
      s3_alu_out <= alu_wb;
      s3_wb_sel  <= wb_sel;
      s3_rf_wen  <= rf_wen;
      s3_csr_wen <= csr_wen;
      s3_ld_type <= ld_type;
      s3_rd      <= rd;
    end
  end

//writeback

logic [31:0] ld_data;
logic [31:0] ld_shifted;

assign ld_shifted=dcache_dout>>{s3_alu_out[1:0], 3'b000};


//loadextend

always_comb begin
  case(s3_ld_type)
    FNC_LB: ld_data={{24{ld_shifted[7]}}, ld_shifted[7:0]};
    FNC_LH: ld_data={{16{ld_shifted[15]}}, ld_shifted[15:0]};
    FNC_LBU: ld_data={24'h0, ld_shifted[7:0]};
    FNC_LHU: ld_data={16'h0, ld_shifted[15:0]};
    default: ld_data=dcache_dout;
  endcase
end

//writeback mux

assign wb_data = (WB_MEM== s3_wb_sel) ? ld_data : s3_alu_out;

always_ff @(posedge clk) begin

  if (reset)
      csr <=32'h0;
    else if (s3_csr_wen)
      csr<=s3_alu_out;
end

//assertions, might need to change depend on names defined in CPU(opcode funct3 wb_data regs)

assert property (@(posedge clk) reset ==1 |=> icache_addr == PC_RESET);
assert property (@(posedge clk) !stall&&opcode == OPC_STORE && funct3 == FNC_SB |-> $countones(dcache_we) == 1);
assert property (@(posedge clk) !stall&&opcode == OPC_STORE && funct3 == FNC_SH |-> $countones(dcache_we) == 2);
assert property (@(posedge clk) !stall&&opcode == OPC_STORE && funct3 == FNC_SW |-> $countones(dcache_we) == 4);

assert property (@(posedge clk) opcode == OPC_LOAD && funct3 == FNC_LB |-> (wb_data[31:8]==24'h0 ||wb_data[31:8]==24'hFFFFFF));
assert property (@(posedge clk) opcode == OPC_LOAD && funct3 == FNC_LH |-> (wb_data[31:16]==16'h0 ||wb_data[31:16]==16'hFFFF));
assert property (@(posedge clk) disable iff(reset) regs[0] == 32'h0);

endmodule

`default_nettype wire