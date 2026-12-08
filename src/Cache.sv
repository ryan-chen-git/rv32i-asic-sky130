`default_nettype none

import const_pkg::*;

module cache #(
  parameter int unsigned LINES          = 64,
  parameter int unsigned CPU_WIDTH      = CPU_INST_BITS,
  parameter int unsigned WORD_ADDR_BITS = CPU_ADDR_BITS - $clog2(CPU_INST_BITS/8)
) (
  input  logic                         clk,
  input  logic                         reset,

  input  logic                         cpu_req_valid,
  output logic                         cpu_req_ready,
  input  logic [WORD_ADDR_BITS-1:0]    cpu_req_addr,
  input  logic [CPU_WIDTH-1:0]         cpu_req_data,
  input  logic [3:0]                   cpu_req_write,

  output logic                         cpu_resp_valid,
  output logic [CPU_WIDTH-1:0]         cpu_resp_data,

  output logic                         mem_req_valid,
  input  logic                         mem_req_ready,
  output logic [WORD_ADDR_BITS-1:$clog2(MEM_DATA_BITS/CPU_WIDTH)] mem_req_addr,
  output logic                         mem_req_rw,
  output logic                         mem_req_data_valid,
  input  logic                         mem_req_data_ready,
  output logic [MEM_DATA_BITS-1:0]     mem_req_data_bits,
  output logic [(MEM_DATA_BITS/8)-1:0] mem_req_data_mask,

  input  logic                         mem_resp_valid,
  input  logic [MEM_DATA_BITS-1:0]     mem_resp_data
);

  // a line is MEM_DATA_CYCLES chunks of MEM_DATA_BITS each (4 x 128 = 512 bits = 16 words)
  // memory moves one chunk per cycle, so cycle k of a transfer moves chunk k
  // word address split: | tag 20 | index 6 | chunk 2 | word 2 |

  localparam int unsigned WORDS   = MEM_DATA_BITS / CPU_WIDTH;                 // how many 32-bit words fit in one chunk (4)
  localparam int unsigned WORD_W  = $clog2(WORDS);                             // bits to pick a word inside a chunk (2)
  localparam int unsigned CHUNK_W = $clog2(MEM_DATA_CYCLES);                   // bits to pick a chunk inside a line (2)
  localparam int unsigned IDX_W   = $clog2(LINES);                             // bits to pick one of the lines (6)
  localparam int unsigned TAG_W   = WORD_ADDR_BITS - IDX_W - CHUNK_W - WORD_W; // whatever is left over is the tag (20)
  localparam logic [CHUNK_W-1:0] LAST_CYCLE = CHUNK_W'(MEM_DATA_CYCLES - 1);   // the 4th transfer cycle, after it the line is done

  // which step the cache is on
  typedef enum logic [2:0] {
    S_INIT,     // clearing the metadata after reset
    S_IDLE,     // taking requests and checking the one from last cycle
    S_WB_RD,    // reading one chunk of the dirty line out of the data srams
    S_WB_REQ,   // sending the write address for that chunk
    S_WB_DATA,  // sending its 128 bits
    S_RF_REQ,   // asking memory for the new line
    S_RF_DATA   // writing the chunks as they come back
  } state_t;

  state_t state;  // current fsm state

  // the request accepted last cycle, the srams are reading it right now
  logic                      lk_valid;  // a request was actually accepted last cycle
  logic [WORD_ADDR_BITS-1:0] lk_addr;   // its word address
  logic [CPU_WIDTH-1:0]      lk_data;   // its store data, ignored for loads
  logic [3:0]                lk_mask;   // its byte write mask, all 0s means its a load

  // lk_addr cut into its fields
  logic [TAG_W-1:0]   lk_tag;    // tag that gets compared against the metadata
  logic [IDX_W-1:0]   lk_idx;    // which line it maps to
  logic [CHUNK_W-1:0] lk_chunk;  // which chunk of that line
  logic [WORD_W-1:0]  lk_word;   // which word of that chunk, which is also which data sram
  assign {lk_tag, lk_idx, lk_chunk, lk_word} = lk_addr;  // just slicing the address top to bottom

  // fields of the incoming request that are needed to start the sram read
  logic [IDX_W-1:0]   req_idx;    // line the cpu is asking for right now
  logic [CHUNK_W-1:0] req_chunk;  // chunk the cpu is asking for right now
  assign req_idx   = cpu_req_addr[WORD_W+CHUNK_W +: IDX_W];  // index bits sit right above chunk and word
  assign req_chunk = cpu_req_addr[WORD_W +: CHUNK_W];        // chunk bits sit right above the word bits

  logic [TAG_W-1:0]     vic_tag;    // tag of the dirty line being written back, saved before the refill replaces it
  logic [CHUNK_W-1:0]   cycle;      // current transfer cycle during writeback and refill (0 to 3)
  logic [IDX_W-1:0]     init_idx;   // metadata entry being cleared after reset
  logic [CPU_WIDTH-1:0] resp_q;     // holds the last read so cpu_resp_data stays put while the cpu is stalled
  logic                 miss_resp;  // a read miss just finished, so the answer goes out this cycle

  // data: 4 of 256x32 side by side, so one row is a 128-bit chunk, row address = {index, chunk}
  // meta: 64x32, one entry per line: [31] valid, [30] dirty, [TAG_W-1:0] tag
  logic [IDX_W+CHUNK_W-1:0]        d_addr;   // row all 4 data srams use this cycle
  logic [WORDS-1:0]                d_we;     // write enable per data sram so just one word can be written
  logic [WORDS-1:0][3:0]           d_wmask;  // byte mask per data sram
  logic [WORDS-1:0][CPU_WIDTH-1:0] d_din;    // write data per data sram
  wire  [WORDS-1:0][CPU_WIDTH-1:0] d_dout;   // read data from all 4, together its one 128-bit chunk

  logic [IDX_W-1:0] m_addr;  // metadata entry this cycle
  logic             m_we;    // metadata write enable
  logic [31:0]      m_din;   // metadata write data
  wire  [31:0]      m_dout;  // metadata read data

  // the srams ignore everything while rstb is low, so the metadata clear happens after reset in S_INIT
  // ce is tied high so they read or write every cycle
  // one sram per word slot, Cache_Data k holds word k of every chunk
  // the instance names match the hardmacro paths par.yml already has (chip_top/core/mem/icache/Cache_Data0 etc)
  sram22_256x32m4w8 Cache_Data0 (
    .clk  (clk),
    .rstb (~reset),
    .ce   (1'b1),
    .we   (d_we[0]),
    .wmask(d_wmask[0]),
    .addr (d_addr),
    .din  (d_din[0]),
    .dout (d_dout[0])
  );

  sram22_256x32m4w8 Cache_Data1 (
    .clk  (clk),
    .rstb (~reset),
    .ce   (1'b1),
    .we   (d_we[1]),
    .wmask(d_wmask[1]),
    .addr (d_addr),
    .din  (d_din[1]),
    .dout (d_dout[1])
  );

  sram22_256x32m4w8 Cache_Data2 (
    .clk  (clk),
    .rstb (~reset),
    .ce   (1'b1),
    .we   (d_we[2]),
    .wmask(d_wmask[2]),
    .addr (d_addr),
    .din  (d_din[2]),
    .dout (d_dout[2])
  );

  sram22_256x32m4w8 Cache_Data3 (
    .clk  (clk),
    .rstb (~reset),
    .ce   (1'b1),
    .we   (d_we[3]),
    .wmask(d_wmask[3]),
    .addr (d_addr),
    .din  (d_din[3]),
    .dout (d_dout[3])
  );

  // one entry per line, wmask is all 1s since the whole entry is always written
  sram22_64x32m4w8 Cache_Tag (
    .clk  (clk),
    .rstb (~reset),
    .ce   (1'b1),
    .we   (m_we),
    .wmask(4'hf),
    .addr (m_addr),
    .din  (m_din),
    .dout (m_dout)
  );

  // fields of the metadata entry the sram read for the request from last cycle
  logic             m_valid;  // that line holds real data
  logic             m_dirty;  // that line was written and memory is out of date
  logic [TAG_W-1:0] m_tag;    // tag currently stored in that line
  assign m_valid = m_dout[31];         // top bit is valid
  assign m_dirty = m_dout[30];         // next bit is dirty
  assign m_tag   = m_dout[TAG_W-1:0];  // tag sits at the bottom, the bits in between are unused

  // what kind of request is in lookup and how it went
  logic lk_write;  // the request in lookup is a store
  logic hit;       // the line has what the request wants
  logic rd_hit;    // load that hit
  logic wr_hit;    // store that hit
  logic miss;      // load or store that missed
  assign lk_write = |lk_mask;                      // any mask bit set means its a store
  assign hit      = m_valid && (m_tag == lk_tag);  // line is valid and holds the same tag
  assign rd_hit   = lk_valid && !lk_write && hit;  // gets answered right now
  assign wr_hit   = lk_valid &&  lk_write && hit;  // gets written this cycle
  assign miss     = lk_valid && !hit;              // has to go to memory

  logic [WORDS-1:0][CPU_WIDTH-1:0] mem_words;  // the chunk coming back from memory split into words
  assign mem_words = mem_resp_data;            // same bits, just indexable by word now

  // read hits dont stall, the old request gets answered and a new one gets taken in the same cycle
  // a write hit needs the srams for the write and a miss needs them for the refill, so ready drops
  logic accept;  // the cpu handed over a request this cycle
  assign cpu_req_ready  = (state == S_IDLE) && !wr_hit && !miss;   // free unless busy with a store or a miss
  assign accept         = cpu_req_valid && cpu_req_ready;          // handshake happens when both are high
  assign cpu_resp_valid = rd_hit || miss_resp;                     // a load hit now or a load miss just finished
  assign cpu_resp_data  = rd_hit ? d_dout[lk_word] : resp_q;       // fresh word on a hit, otherwise the saved one

  // a read request gets the whole line back over MEM_DATA_CYCLES cycles, a write is one address + one chunk
  assign mem_req_valid      = (state == S_WB_REQ) || (state == S_RF_REQ);  // memory only gets asked in the two request states
  assign mem_req_rw         = (state == S_WB_REQ);                          // 1 = write for writeback, 0 = read for refill
  assign mem_req_addr       = (state == S_WB_REQ) ? {vic_tag, lk_idx, cycle}            // writeback goes to the old line one chunk at a time
                                                  : {lk_tag, lk_idx, {CHUNK_W{1'b0}}};  // refill asks for chunk 0 and memory sends all 4
  assign mem_req_data_valid = (state == S_WB_DATA);  // the chunk is ready to send
  assign mem_req_data_bits  = d_dout;                // the chunk the data srams are reading
  assign mem_req_data_mask  = '1;                    // writeback always writes the full chunk

  // keeps the old bytes where the mask is 0 and takes the new bytes where its 1
  function automatic logic [CPU_WIDTH-1:0] merge(input logic [CPU_WIDTH-1:0] old_w,
                                                input logic [CPU_WIDTH-1:0] new_w,
                                                input logic [3:0]           mask);
    logic [CPU_WIDTH-1:0] w;  // the merged word
    for (int b = 0; b < 4; b++) w[8*b +: 8] = mask[b] ? new_w[8*b +: 8] : old_w[8*b +: 8];  // one byte at a time
    return w;
  endfunction

  always_comb begin
    // by default the srams read whatever the cpu is asking for, in case it gets accepted
    d_addr  = {req_idx, req_chunk};  // read the row the cpu wants
    d_we    = '0;                    // no data writes
    d_wmask = '0;                    // no bytes picked
    d_din   = '0;                    // nothing to write
    m_addr  = req_idx;               // read the metadata for the line the cpu wants
    m_we    = 1'b0;                  // no metadata write
    m_din   = '0;                    // nothing to write

    case (state)
      S_INIT: begin
        m_addr = init_idx;  // walk through every entry
        m_we   = 1'b1;      // write 0s so valid = 0 and dirty = 0
      end

      S_IDLE: if (lk_valid && lk_write) begin
        // a store is in lookup and ready is low, so the srams point at its chunk
        d_addr = {lk_idx, lk_chunk};  // row the store goes to
        m_addr = lk_idx;              // metadata entry for that line
        if (hit) begin
          // only the sram holding that word gets written, the mask picks the bytes
          d_we[lk_word]    = 1'b1;     // write enable just for that word
          d_wmask[lk_word] = lk_mask;  // only the bytes the store touches
          d_din[lk_word]   = lk_data;  // the store data
          m_we             = 1'b1;     // mark the line dirty
          m_din            = {1'b1, 1'b1, {(30-TAG_W){1'b0}}, lk_tag};  // valid, dirty, same tag
        end
      end

      // keep the row address steady so dout stays valid while memory takes its time
      S_WB_RD   : d_addr = {lk_idx, cycle};
      S_WB_REQ  : d_addr = {lk_idx, cycle};
      S_WB_DATA : d_addr = {lk_idx, cycle};

      S_RF_DATA: begin
        d_addr = {lk_idx, cycle};  // row for the chunk arriving this cycle
        m_addr = lk_idx;           // metadata entry for the new line
        if (mem_resp_valid) begin
          d_we    = '1;             // all 4 srams write
          d_wmask = '1;             // every byte
          d_din   = mem_resp_data;  // the chunk from memory
          // write miss: the store bytes get dropped into their chunk on the way in
          if (lk_write && cycle == lk_chunk)
            d_din[lk_word] = merge(mem_words[lk_word], lk_data, lk_mask);
          if (cycle == LAST_CYCLE) begin
            // last chunk is in, so the line is valid with the new tag now
            m_we  = 1'b1;
            m_din = {1'b1, lk_write, {(30-TAG_W){1'b0}}, lk_tag};  // dirty right away if it was a store
          end
        end
      end

      default: ;  // S_RF_REQ just uses the defaults
    endcase
  end

  always_ff @(posedge clk) begin
    if (reset) begin
      state     <= S_INIT;  // metadata gets cleared first
      init_idx  <= '0;      // clearing starts at entry 0
      lk_valid  <= 1'b0;    // nothing in lookup
      miss_resp <= 1'b0;    // no answer pending
      cycle     <= '0;      // counter starts at 0
      resp_q    <= '0;      // so cpu_resp_data isnt x at the start
    end else begin
      lk_valid  <= accept;  // whatever gets accepted this cycle is in lookup next cycle
      miss_resp <= 1'b0;    // only high for one cycle

      if (accept) begin
        // save the request so it is still around while the srams read
        lk_addr <= cpu_req_addr;
        lk_data <= cpu_req_data;
        lk_mask <= cpu_req_write;
      end

      if (rd_hit) resp_q <= d_dout[lk_word];  // keep the hit word around in case the cpu is stalled

      case (state)
        S_INIT: begin
          init_idx <= init_idx + 1'b1;                         // next entry
          if (init_idx == IDX_W'(LINES - 1)) state <= S_IDLE;  // all entries cleared, start taking requests
        end

        S_IDLE: if (miss) begin
          // lk_* keeps the missed request since nothing new gets accepted
          vic_tag <= m_tag;  // old tag is needed for the writeback address
          cycle   <= '0;     // start at chunk 0
          // if/else instead of a ? : on the enum
          if (m_valid && m_dirty) state <= S_WB_RD;   // only write back if the old line is dirty
          else                    state <= S_RF_REQ;  // clean or empty line, go straight to the refill
        end

        S_WB_RD: state <= S_WB_REQ;  // dout has the chunk next cycle

        S_WB_REQ: if (mem_req_ready) state <= S_WB_DATA;  // memory took the address

        S_WB_DATA: if (mem_req_data_ready) begin
          // memory took the chunk
          if (cycle == LAST_CYCLE) begin
            cycle <= '0;        // reset for the refill
            state <= S_RF_REQ;  // whole line written back, now get the new one
          end else begin
            cycle <= cycle + 1'b1;  // next chunk
            state <= S_WB_RD;       // it gets read out of the srams first
          end
        end

        S_RF_REQ: if (mem_req_ready) state <= S_RF_DATA;  // memory took the read, chunks start next cycle

        S_RF_DATA: if (mem_resp_valid) begin
          if (!lk_write && cycle == lk_chunk) resp_q <= mem_words[lk_word];  // grab the word the load wanted as it goes by
          if (cycle == LAST_CYCLE) begin
            cycle     <= '0;         // reset for next time
            state     <= S_IDLE;     // line is in, back to taking requests
            miss_resp <= !lk_write;  // loads get their answer next cycle, stores dont need one
          end else begin
            cycle <= cycle + 1'b1;   // next chunk
          end
        end

        default: state <= S_IDLE;  // shouldnt happen, just go back to idle
      endcase
    end
  end

endmodule

`default_nettype wire