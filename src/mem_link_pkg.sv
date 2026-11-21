`default_nettype none

package mem_link_pkg;

  import const_pkg::*;

  localparam int LINK_W = 16;

  localparam logic [1:0] LINK_RESP  = 2'b00;
  localparam logic [1:0] LINK_READ  = 2'b01;
  localparam logic [1:0] LINK_WRITE = 2'b10;
  localparam logic [1:0] LINK_CSR   = 2'b11;

  localparam int HDR_TYPE_LSB = LINK_W - 2;
  localparam int HDR_TAG_LSB  = HDR_TYPE_LSB - MEM_TAG_BITS;
  localparam int HDR_SEQ_BIT  = HDR_TAG_LSB - 1;
  localparam int HDR_PAD      = HDR_SEQ_BIT;

  localparam int DATA_HWORDS   = MEM_DATA_BITS / LINK_W;
  localparam int READ_LEN      = 3;
  localparam int WRITE_LEN     = 4 + DATA_HWORDS;
  localparam int WRITE_SEQ_LEN = 1 + DATA_HWORDS;
  localparam int CSR_LEN       = 3;
  localparam int RESP_LEN      = 1 + MEM_DATA_CYCLES * DATA_HWORDS;
  localparam int MAX_TX_LEN    = WRITE_LEN;

endpackage : mem_link_pkg
