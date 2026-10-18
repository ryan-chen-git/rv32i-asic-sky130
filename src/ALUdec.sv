`default_nettype none

// Module: ALUdec
// Desc:   Sets the ALU operation
// Inputs:
//   opcode          : instruction opcode
//   funct           : funct3 field (for R-type / I-type instructions)
//   add_rshift_type : distinguishes ADD vs SUB, or SRL vs SRA
// Outputs:
//   ALUop           : selects the ALU operation

import opcode_pkg::*;
import alu_op_pkg::*;

module ALUdec (
  input  logic [6:0] opcode,
  input  logic [2:0] funct,
  input  logic       add_rshift_type,
  output alu_op_t    ALUop
);

  // Implement your ALU decoder here, then delete this comment
  always_comb begin
    // most instructions need the ADD operation, so set as default
    ALUop = ALU_ADD;
    
    case (opcode)
      OPC_ARI_RTYPE, 
      OPC_ARI_ITYPE: begin
        case (funct)
          // if the instruction is R-type and add_rshift_type is 1 (bit 30), then SUB, otherwise ADD
          3'b000: ALUop = (opcode == OPC_ARI_RTYPE && add_rshift_type) ? ALU_SUB : ALU_ADD;
          3'b001: ALUop = ALU_SLL;
          3'b010: ALUop = ALU_SLT;
          3'b011: ALUop = ALU_SLTU;
          3'b100: ALUop = ALU_XOR;
          // same as before, add_rshift_type (bit 30) determines SRA or SRL
          3'b101: ALUop = add_rshift_type ? ALU_SRA : ALU_SRL;
          3'b110: ALUop = ALU_OR;
          3'b111: ALUop = ALU_AND;
          default: ALUop = ALU_XXX;
        endcase
      end
      OPC_LUI: ALUop = ALU_COPY_B; // lui needs to pass B across ALU
      default: ALUop = ALU_ADD; // load, store, branch, jal, jalr, auipc
    endcase
  end

endmodule
