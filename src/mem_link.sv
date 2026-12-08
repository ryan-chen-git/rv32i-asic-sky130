`default_nettype none

import const_pkg::*;
import mem_link_pkg::*;

module mem_link (
  input  logic                          clk,
  input  logic                          reset,

  input  logic                          mem_req_valid,
  output logic                          mem_req_ready,
  input  logic                          mem_req_rw,
  input  logic [MEM_ADDR_BITS-1:0]      mem_req_addr,
  input  logic [MEM_TAG_BITS-1:0]       mem_req_tag,

  input  logic                          mem_req_data_valid,
  output logic                          mem_req_data_ready,
  input  logic [MEM_DATA_BITS-1:0]      mem_req_data_bits,
  input  logic [(MEM_DATA_BITS/8)-1:0]  mem_req_data_mask,

  output logic                          mem_resp_valid,
  output logic [MEM_DATA_BITS-1:0]      mem_resp_data,
  output logic [MEM_TAG_BITS-1:0]       mem_resp_tag,

  input  logic [31:0]                   csr,

  output logic [LINK_W-1:0]             tx_data,
  output logic                          tx_valid,
  input  logic                          tx_ready,
  input  logic [LINK_W-1:0]             rx_data,
  input  logic                          rx_valid
);

  localparam int WB_DEPTH = MEM_DATA_CYCLES;
  localparam int WB_PTR   = $clog2(WB_DEPTH);
  localparam int LINE_LSB = $clog2(MEM_DATA_CYCLES);
  localparam int MASK_W   = MEM_DATA_BITS / 8;
  localparam int TX_W     = MAX_TX_LEN * LINK_W;
  localparam int ADDR_PAD = 2 * LINK_W - MEM_ADDR_BITS;

  logic [TX_W-1:0]                 tx_shift;
  logic [$clog2(MAX_TX_LEN+1)-1:0] tx_left;
  logic                            tx_load;

  assign tx_valid = (tx_left != '0);
  assign tx_data  = tx_shift[LINK_W-1:0];
  assign tx_load  = !tx_valid || (tx_left == 1 && tx_ready);

  logic [MEM_ADDR_BITS-1:0] wb_addr [0:WB_DEPTH-1];
  logic [MASK_W-1:0]        wb_mask [0:WB_DEPTH-1];
  logic [MEM_DATA_BITS-1:0] wb_data [0:WB_DEPTH-1];
  logic [WB_DEPTH-1:0]      wb_valid;
  logic [WB_PTR-1:0]        wb_head, wb_tail;
  logic                     wb_empty, wb_full;
  logic [MEM_ADDR_BITS-1:0] wb_out_addr;
  logic [MASK_W-1:0]        wb_out_mask;
  logic [MEM_DATA_BITS-1:0] wb_out_data;

  assign wb_empty    = !wb_valid[wb_head];
  assign wb_full     = wb_valid[wb_tail];
  assign wb_out_addr = wb_addr[wb_head];
  assign wb_out_mask = wb_mask[wb_head];
  assign wb_out_data = wb_data[wb_head];

  logic                     wr_wait;
  logic [MEM_ADDR_BITS-1:0] wr_addr;
  logic                     rd_pend, rd_busy;
  logic [MEM_ADDR_BITS-1:0] rd_addr;
  logic [MEM_TAG_BITS-1:0]  rd_tag;
  logic [MEM_ADDR_BITS-1:0] rd_sel_addr;
  logic [MEM_TAG_BITS-1:0]  rd_sel_tag;
  logic                     rd_req;
  logic                     rd_alias;
  logic [WB_DEPTH-1:0]      wb_hit;
  logic [31:0]              csr_sent;
  logic                     csr_pending;

  logic                     last_wr_valid;
  logic [MEM_ADDR_BITS-1:0] last_wr_addr;
  logic [MASK_W-1:0]        last_wr_mask;
  logic                     wb_seq;

  assign csr_pending = (csr != csr_sent);
  assign rd_sel_addr = rd_pend ? rd_addr : mem_req_addr;
  assign rd_sel_tag  = rd_pend ? rd_tag  : mem_req_tag;

  genvar i;
  generate
    for (i = 0; i < WB_DEPTH; i = i + 1) begin : g_alias
      assign wb_hit[i] = wb_valid[i] &&
                         wb_addr[i][MEM_ADDR_BITS-1:LINE_LSB] == rd_sel_addr[MEM_ADDR_BITS-1:LINE_LSB];
    end
  endgenerate
  assign rd_alias = |wb_hit;

  assign wb_seq = last_wr_valid && wb_out_addr == last_wr_addr + 1'b1 && wb_out_mask == last_wr_mask;

  assign mem_req_ready      = !wr_wait && !rd_busy;
  assign mem_req_data_ready = wr_wait && !wb_full;

  logic accept_req, accept_data, send_rd, send_wr, send_csr;
  assign accept_req  = mem_req_valid && mem_req_ready;
  assign accept_data = mem_req_data_valid && mem_req_data_ready;
  assign rd_req      = rd_pend || (accept_req && !mem_req_rw);
  assign send_rd     = tx_load && rd_req && !rd_alias;
  assign send_wr     = tx_load && !send_rd && !wb_empty;
  assign send_csr    = tx_load && !send_rd && !send_wr && csr_pending;

  logic [LINK_W-1:0]   rd_hdr, wr_hdr, csr_hdr;
  logic [2*LINK_W-1:0] rd_addr_w, wr_addr_w;
  logic [TX_W-1:0]     rd_msg, wr_msg, csr_msg;

  assign rd_hdr    = {LINK_READ, rd_sel_tag, 1'b0, {HDR_PAD{1'b0}}};
  assign wr_hdr    = {LINK_WRITE, {MEM_TAG_BITS{1'b0}}, wb_seq, {HDR_PAD{1'b0}}};
  assign csr_hdr   = {LINK_CSR, {MEM_TAG_BITS{1'b0}}, 1'b0, {HDR_PAD{1'b0}}};
  assign rd_addr_w = {{ADDR_PAD{1'b0}}, rd_sel_addr};
  assign wr_addr_w = {{ADDR_PAD{1'b0}}, wb_out_addr};

  assign rd_msg  = {{(TX_W-3*LINK_W){1'b0}}, rd_addr_w[LINK_W-1:0], rd_addr_w[2*LINK_W-1:LINK_W], rd_hdr};
  assign wr_msg  = wb_seq ? {{(TX_W-MEM_DATA_BITS-LINK_W){1'b0}}, wb_out_data, wr_hdr}
                          : {wb_out_data, wb_out_mask, wr_addr_w[LINK_W-1:0], wr_addr_w[2*LINK_W-1:LINK_W], wr_hdr};
  assign csr_msg = {{(TX_W-3*LINK_W){1'b0}}, csr[LINK_W-1:0], csr[2*LINK_W-1:LINK_W], csr_hdr};

  logic [$clog2(RESP_LEN)-1:0]     rx_cnt, rx_cnt_m1;
  logic [$clog2(DATA_HWORDS)-1:0]  rx_hw;
  logic [MEM_TAG_BITS-1:0]         rx_tag;
  logic [MEM_DATA_BITS-LINK_W-1:0] rx_buf;

  assign rx_cnt_m1 = rx_cnt - 1'b1;
  assign rx_hw     = rx_cnt_m1[$clog2(DATA_HWORDS)-1:0];

  always_ff @(posedge clk) begin
    if (accept_data) begin
      wb_addr[wb_tail] <= wr_addr;
      wb_mask[wb_tail] <= mem_req_data_mask;
      wb_data[wb_tail] <= mem_req_data_bits;
    end
  end

  always_ff @(posedge clk) begin
    if (reset) begin
      tx_left        <= '0;
      tx_shift       <= '0;
      wb_valid       <= '0;
      wb_head        <= '0;
      wb_tail        <= '0;
      wr_wait        <= 1'b0;
      rd_pend        <= 1'b0;
      rd_busy        <= 1'b0;
      csr_sent       <= 32'd0;
      last_wr_valid  <= 1'b0;
      rx_cnt         <= '0;
      mem_resp_valid <= 1'b0;
    end else begin
      if (tx_valid && tx_ready) begin
        tx_shift <= tx_shift >> LINK_W;
        tx_left  <= tx_left - 1'b1;
      end

      if (send_rd) begin
        tx_shift <= rd_msg;
        tx_left  <= READ_LEN;
      end else if (send_wr) begin
        tx_shift      <= wr_msg;
        tx_left       <= wb_seq ? WRITE_SEQ_LEN : WRITE_LEN;
        last_wr_valid <= 1'b1;
        last_wr_addr  <= wb_out_addr;
        last_wr_mask  <= wb_out_mask;
      end else if (send_csr) begin
        tx_shift <= csr_msg;
        tx_left  <= CSR_LEN;
        csr_sent <= csr;
      end

      if (accept_req && mem_req_rw) begin
        wr_wait <= 1'b1;
        wr_addr <= mem_req_addr;
      end else if (accept_req) begin
        rd_pend <= !send_rd;
        rd_busy <= 1'b1;
        rd_addr <= mem_req_addr;
        rd_tag  <= mem_req_tag;
      end
      if (accept_data) wr_wait <= 1'b0;
      if (send_rd && rd_pend) rd_pend <= 1'b0;

      if (accept_data) begin
        wb_valid[wb_tail] <= 1'b1;
        wb_tail           <= wb_tail + 1'b1;
      end
      if (send_wr) begin
        wb_valid[wb_head] <= 1'b0;
        wb_head           <= wb_head + 1'b1;
      end

      mem_resp_valid <= 1'b0;
      if (rx_valid) begin
        if (rx_cnt == '0) begin
          rx_tag <= rx_data[HDR_TAG_LSB +: MEM_TAG_BITS];
          rx_cnt <= rx_cnt + 1'b1;
        end else begin
          rx_cnt <= (rx_cnt == RESP_LEN - 1) ? '0 : rx_cnt + 1'b1;
          if (rx_hw == DATA_HWORDS - 1) begin
            mem_resp_valid <= 1'b1;
            mem_resp_tag   <= rx_tag;
            mem_resp_data  <= {rx_data, rx_buf};
            if (rx_cnt == RESP_LEN - 1) rd_busy <= 1'b0;
          end else begin
            rx_buf[rx_hw*LINK_W +: LINK_W] <= rx_data;
          end
        end
      end
    end
  end

endmodule
