// =============================================================================
// Module      : async_tx_fifo
// Description : Black-box interface for the TX Asynchronous FIFO
//               (axi_clk write domain -> tx_clk read domain).
//
// Timing & ASIC PD Notes:
//   - Read latency is 1-cycle synchronous (SRAM-friendly): asserting `rd_en`
//     when `!rd_empty` on posedge `rd_clk` produces valid `rd_data`/`rd_user`/
//     `rd_last` with `rd_valid = 1'b1` on the next posedge `rd_clk`.
//   - Keeping 1-cycle registered read outputs allows swapping between a
//     flip-flop memory array and a dual-port SRAM macro during ASIC PD.
//   - Supports both word-level (`rd_empty`) and frame-level (`wr_last` ->
//     `rd_pkt_avail`) consumption depending on the TX buffering strategy.
// =============================================================================

module async_tx_fifo #(
    parameter int DATA_W = 32,  // Data width (e.g., 32 for AXI-Stream or 8 for byte-wide)
    parameter int USER_W = 4,   // Sideband width (e.g., tkeep[3:0])
    parameter int DEPTH  = 512  // Number of entries (power of 2; 512 x 32b = 2 KB)
) (
    // -------------------------------------------------------------------------
    // Write Domain (axi_clk)
    // -------------------------------------------------------------------------
    input  logic              wr_clk,
    input  logic              wr_rst_n,   // Active-low reset synchronized to wr_clk
    input  logic              wr_en,      // Push word when !wr_full
    input  logic [DATA_W-1:0] wr_data,
    input  logic [USER_W-1:0] wr_user,    // Sideband metadata (e.g., tkeep)
    input  logic              wr_last,    // End-of-frame marker (tlast)
    output logic              wr_full,    // FIFO cannot accept more words

    // -------------------------------------------------------------------------
    // Read Domain (tx_clk)
    // -------------------------------------------------------------------------
    input  logic              rd_clk,
    input  logic              rd_rst_n,   // Active-low reset synchronized to rd_clk
    input  logic              rd_en,      // Pop word when !rd_empty (1-cycle read latency)
    output logic [DATA_W-1:0] rd_data,
    output logic [USER_W-1:0] rd_user,
    output logic              rd_last,
    output logic              rd_valid,   // High for 1 cycle when rd_data is valid
    output logic              rd_empty,   // FIFO has no words available
    output logic              rd_pkt_avail // High when >= 1 complete frame is buffered
);

    // -------------------------------------------------------------------------
    // TODO: Async CDC FIFO RTL implementation (FF-based & SRAM-backed variants)
    //       Temporary stub tie-offs below allow top-level/wrapper compilation.
    // -------------------------------------------------------------------------
    assign wr_full      = 1'b0;
    assign rd_data      = '0;
    assign rd_user      = '0;
    assign rd_last      = 1'b0;
    assign rd_valid     = 1'b0;
    assign rd_empty     = 1'b1;
    assign rd_pkt_avail = 1'b0;

endmodule
