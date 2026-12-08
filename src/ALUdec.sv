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
          FNC_ADD_SUB: ALUop = (opcode == OPC_ARI_RTYPE && add_rshift_type == FNC2_SUB) ? ALU_SUB : ALU_ADD;
          FNC_SLL:     ALUop = ALU_SLL;
          FNC_SLT:     ALUop = ALU_SLT;
          FNC_SLTU:    ALUop = ALU_SLTU;
          FNC_XOR:     ALUop = ALU_XOR;
          // same as before, add_rshift_type (bit 30) determines SRA or SRL
          FNC_SRL_SRA: ALUop = add_rshift_type == FNC2_SRA ? ALU_SRA : ALU_SRL;
          FNC_OR:      ALUop = ALU_OR;
          FNC_AND:     ALUop = ALU_AND;
          default:     ALUop = ALU_XXX;
        endcase
      end
      OPC_LUI: ALUop = ALU_COPY_B; // lui needs to pass B across ALU
      default: ALUop = ALU_ADD; // load, store, branch, jal, jalr, auipc
    endcase
  end

endmodule

`default_nettype wire