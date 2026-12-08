`default_nettype none

import opcode_pkg::*;

module StoreMask (
    input logic [2:0] funct3,
    input logic [1:0] addr_offset,
    output logic [3:0] store_mask,

    input logic [31:0] store_data_in,
    output logic [31:0] store_data_out
);

always_comb begin
    store_mask=4'b0000;
    store_data_out=32'h0;
    case (funct3)
        FNC_SH: begin
            store_data_out = {2{store_data_in[15:0]}};
            case(addr_offset)
                2'b00: store_mask=4'b0011;
                2'b10: store_mask=4'b1100;
            endcase
        end
        FNC_SB: begin
            store_data_out = {4{store_data_in[7:0]}};
            case(addr_offset)
                2'b00: store_mask=4'b0001;
                2'b01: store_mask=4'b0010;
                2'b10: store_mask=4'b0100;
                2'b11: store_mask=4'b1000;
            endcase
        end

        FNC_SW: begin
            store_mask=4'b1111;
            store_data_out = store_data_in[31:0];
        end
    endcase
end

endmodule

`default_nettype wire