`default_nettype none

import Opcode_pkg::*;

module StoreMask (
    input logic [2:0] funct3,
    input logic [1:0] addr_offset,
    output logic [3:0] store_mask

);

always_comb begin
    case (funct3)
        FNC_SW: store_mask=4'b1111;

        FNC_SH: begin
            case(addr_offset)
                2'b00: store_mask=4'b0011;
                2'b10: store_mask=4'b1100;
            endcase
        end
        FNC_SB: begin
            case(addr_offset)
                store_mask=4'b0001;
                store_mask=4'b0010;
                store_mask=4'b0100;
                store_mask=4'b1000;
            endcase
        end
    endcase
end

endmodule

