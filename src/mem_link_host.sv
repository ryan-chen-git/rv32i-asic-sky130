`default_nettype none

import const_pkg::*;
import mem_link_pkg::*;

module mem_link_host #(
  parameter real OUT_DELAY = 4.0
) (
  input  logic              clk,
  input  logic              reset,
  input  logic              verbose,

  input  logic [LINK_W-1:0] tx_data,
  input  logic              tx_valid,
  output logic              tx_ready,

  output logic [LINK_W-1:0] rx_data,
  output logic              rx_valid,

  output logic [31:0]       csr
);

  localparam int DEPTH     = 2*1024*1024;
  localparam int ROW_BITS  = $clog2(DEPTH);
  localparam int LINE_LSB  = $clog2(MEM_DATA_CYCLES);
  localparam int RXQ_DEPTH = 2 * RESP_LEN;

  logic [MEM_DATA_BITS-1:0] ram [0:DEPTH-1];

  integer z;
  initial begin
    for (z = 0; z < DEPTH; z = z + 1) ram[z] = '0;
  end

  integer stall_pct;
  initial begin
    if (!$value$plusargs("link_stall=%d", stall_pct)) stall_pct = 0;
  end

  integer stderr = 32'h80000002;

  logic [LINK_W-1:0] msg [0:MAX_TX_LEN-1];
  integer            msg_cnt;
  integer            msg_len;
  logic [LINK_W-1:0] hdr;

  logic [LINK_W-1:0] rxq [0:RXQ_DEPTH-1];
  integer            rxq_head;
  integer            rxq_count;

  logic [MEM_ADDR_BITS-1:0] addr;
  logic [MEM_ADDR_BITS-1:0] last_wr_addr;
  logic [15:0]              mask;
  logic [15:0]              last_wr_mask;
  logic [MEM_DATA_BITS-1:0] wdata, bmask;
  logic [ROW_BITS-1:0]      row;
  integer                   b, h, d0;

  always @(posedge clk) begin
    if (reset) begin
      msg_cnt = 0;
    end else if (tx_valid === 1'b1 && tx_ready === 1'b1) begin
      if (^tx_data === 1'bx) $fatal(1, "mem_link_host: X on tx_data");
      msg[msg_cnt] = tx_data;
      hdr = msg[0];
      case (hdr[HDR_TYPE_LSB +: 2])
        LINK_READ:  msg_len = READ_LEN;
        LINK_WRITE: msg_len = hdr[HDR_SEQ_BIT] ? WRITE_SEQ_LEN : WRITE_LEN;
        LINK_CSR:   msg_len = CSR_LEN;
        default:    msg_len = 1;
      endcase
      if (msg_cnt + 1 < msg_len) begin
        msg_cnt = msg_cnt + 1;
      end else begin
        msg_cnt = 0;
        addr = {msg[1], msg[2]};
        case (msg[0][HDR_TYPE_LSB +: 2])
          LINK_READ: begin
            if (verbose) $fdisplay(stderr, "MB: rw=0 addr=%x", {addr, 4'd0});
            rxq[(rxq_head + rxq_count) % RXQ_DEPTH] = {LINK_RESP, msg[0][HDR_TAG_LSB +: MEM_TAG_BITS], 1'b0, {HDR_PAD{1'b0}}};
            rxq_count = rxq_count + 1;
            for (b = 0; b < MEM_DATA_CYCLES; b = b + 1) begin
              row = {addr[ROW_BITS-1:LINE_LSB], b[LINE_LSB-1:0]};
              for (h = 0; h < DATA_HWORDS; h = h + 1) begin
                rxq[(rxq_head + rxq_count) % RXQ_DEPTH] = ram[row][h*LINK_W +: LINK_W];
                rxq_count = rxq_count + 1;
              end
            end
          end
          LINK_WRITE: begin
            if (msg[0][HDR_SEQ_BIT]) begin
              addr = last_wr_addr + 1'b1;
              mask = last_wr_mask;
              d0   = 1;
            end else begin
              mask = msg[3];
              d0   = 4;
            end
            if (verbose) $fdisplay(stderr, "MB: rw=1 addr=%x", {addr, 4'd0});
            for (h = 0; h < DATA_HWORDS; h = h + 1) wdata[h*LINK_W +: LINK_W] = msg[d0+h];
            for (h = 0; h < MEM_DATA_BITS/8; h = h + 1) bmask[h*8 +: 8] = {8{mask[h]}};
            row      = addr[ROW_BITS-1:0];
            ram[row] = (ram[row] & ~bmask) | (wdata & bmask);
            last_wr_addr = addr;
            last_wr_mask = mask;
          end
          LINK_CSR: begin
            csr = {msg[1], msg[2]};
          end
          default: begin
            $fatal(1, "mem_link_host: unexpected message header %h", msg[0]);
          end
        endcase
      end
    end
  end

  logic [31:0] stall_roll;

  initial begin
    csr       = 32'd0;
    rx_valid  = 1'b0;
    rx_data   = '0;
    tx_ready  = 1'b1;
    msg_cnt   = 0;
    rxq_head  = 0;
    rxq_count = 0;
  end

  always @(posedge clk) begin
    #(OUT_DELAY);
    if (reset) begin
      rxq_head  = 0;
      rxq_count = 0;
      rx_valid  = 1'b0;
      rx_data   = '0;
      tx_ready  = 1'b1;
    end else begin
      if (rxq_count > 0) begin
        rx_valid  = 1'b1;
        rx_data   = rxq[rxq_head];
        rxq_head  = (rxq_head + 1) % RXQ_DEPTH;
        rxq_count = rxq_count - 1;
      end else begin
        rx_valid = 1'b0;
        rx_data  = '0;
      end
      stall_roll = $random;
      tx_ready = (stall_pct == 0) || ((stall_roll % 100) >= stall_pct);
    end
  end

endmodule
