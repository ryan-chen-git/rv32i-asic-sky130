`default_nettype none

import const_pkg::*;
import mem_link_pkg::*;

module chip_top (
  inout wire [43:0] pad,
  inout wire        reset_pad
`ifdef USE_POWER_PINS
  ,
  inout wire        VDD, VSS, VDDA, VDDIO
`endif
);

  localparam int PAD_CLK      = 0;
  localparam int PAD_RX_DATA  = 1;
  localparam int PAD_RX_VALID = 17;
  localparam int PAD_TX_READY = 18;
  localparam int PAD_TX_DATA  = 19;
  localparam int PAD_TX_VALID = 35;

  localparam logic [43:0] INPUT_MASK  = (44'b1 << 19) - 1;
  localparam logic [43:0] OUTPUT_MASK = ((44'b1 << 17) - 1) << 19;

  wire [43:0] io_in, io_out, io_oeb;
  wire        reset_in;

  padframe #(
    .INPUT_MASK (INPUT_MASK),
    .OUTPUT_MASK(OUTPUT_MASK),
    .BIDIR_MASK (44'b0)
  ) frame (
    .pad(pad), .reset_pad(reset_pad),
`ifdef USE_POWER_PINS
    .VDD(VDD), .VSS(VSS), .VDDA(VDDA), .VDDIO(VDDIO),
`endif
    .io_in(io_in), .io_out(io_out), .io_oeb(io_oeb),
    .reset_in(reset_in)
  );

  wire clk = io_in[PAD_CLK];

  logic [1:0] reset_sync;
  always_ff @(posedge clk or posedge reset_in) begin
    if (reset_in) reset_sync <= 2'b11;
    else          reset_sync <= {reset_sync[0], 1'b0};
  end
  wire reset = reset_sync[1];

  logic                         mem_req_valid, mem_req_ready, mem_req_rw;
  logic [MEM_ADDR_BITS-1:0]     mem_req_addr;
  logic [MEM_TAG_BITS-1:0]      mem_req_tag;
  logic                         mem_req_data_valid, mem_req_data_ready;
  logic [MEM_DATA_BITS-1:0]     mem_req_data_bits;
  logic [(MEM_DATA_BITS/8)-1:0] mem_req_data_mask;
  logic                         mem_resp_valid;
  logic [MEM_TAG_BITS-1:0]      mem_resp_tag;
  logic [MEM_DATA_BITS-1:0]     mem_resp_data;
  logic [31:0]                  csr;

  riscv_top core (
    .clk               (clk),
    .reset             (reset),
    .mem_req_valid     (mem_req_valid),
    .mem_req_ready     (mem_req_ready),
    .mem_req_rw        (mem_req_rw),
    .mem_req_addr      (mem_req_addr),
    .mem_req_tag       (mem_req_tag),
    .mem_req_data_valid(mem_req_data_valid),
    .mem_req_data_ready(mem_req_data_ready),
    .mem_req_data_bits (mem_req_data_bits),
    .mem_req_data_mask (mem_req_data_mask),
    .mem_resp_valid    (mem_resp_valid),
    .mem_resp_tag      (mem_resp_tag),
    .mem_resp_data     (mem_resp_data),
    .csr               (csr)
  );

  logic [LINK_W-1:0] tx_data;
  logic              tx_valid;

  mem_link link (
    .clk               (clk),
    .reset             (reset),
    .mem_req_valid     (mem_req_valid),
    .mem_req_ready     (mem_req_ready),
    .mem_req_rw        (mem_req_rw),
    .mem_req_addr      (mem_req_addr),
    .mem_req_tag       (mem_req_tag),
    .mem_req_data_valid(mem_req_data_valid),
    .mem_req_data_ready(mem_req_data_ready),
    .mem_req_data_bits (mem_req_data_bits),
    .mem_req_data_mask (mem_req_data_mask),
    .mem_resp_valid    (mem_resp_valid),
    .mem_resp_data     (mem_resp_data),
    .mem_resp_tag      (mem_resp_tag),
    .csr               (csr),
    .tx_data           (tx_data),
    .tx_valid          (tx_valid),
    .tx_ready          (io_in[PAD_TX_READY]),
    .rx_data           (io_in[PAD_RX_DATA +: LINK_W]),
    .rx_valid          (io_in[PAD_RX_VALID])
  );

  assign io_out = {8'b0, tx_valid, tx_data, 19'b0};
  assign io_oeb = ~OUTPUT_MASK;

endmodule
