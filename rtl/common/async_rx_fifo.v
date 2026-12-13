// =============================================================================
// Module      : async_rx_fifo
// Description : Basic black-box interface for the RX Asynchronous FIFO
//               (rx_clk write domain -> axi_clk read domain).
//
// Timing & ASIC PD Notes:
//   - Read latency is 1-cycle synchronous (SRAM-friendly): asserting `rd_en`
//     when `!rd_empty` on posedge `rd_clk` produces valid `rd_data`/`rd_user`/
//     `rd_last` with `rd_valid = 1'b1` on the next posedge `rd_clk`.
//   - Keeping 1-cycle registered read outputs allows swapping between a
//     flip-flop memory array and a dual-port SRAM macro during ASIC PD.
// =============================================================================

module async_rx_fifo #(
    parameter DATA_W = 32,  // Data width (e.g., 32 for AXI-Stream or 8 for byte-wide)
    parameter USER_W = 4,   // Sideband metadata width (e.g., tkeep[3:0])
    parameter DEPTH  = 512  // Number of entries (power of 2; 512 x 32b = 2 KB)
) (
    // -------------------------------------------------------------------------
    // Write Domain (rx_clk)
    // -------------------------------------------------------------------------
    input  wire              wr_clk,
    input  wire              wr_rst_n,   // Active-low reset synchronized to wr_clk
    input  wire              wr_en,      // Push word when !wr_full
    input  wire [DATA_W-1:0] wr_data,
    input  wire [USER_W-1:0] wr_user,    // Sideband metadata (e.g., tkeep)
    input  wire              wr_last,    // End-of-frame marker (tlast)
    output wire              wr_full,    // FIFO cannot accept more words

    // -------------------------------------------------------------------------
    // Read Domain (axi_clk)
    // -------------------------------------------------------------------------
    input  wire              rd_clk,
    input  wire              rd_rst_n,   // Active-low reset synchronized to rd_clk
    input  wire              rd_en,      // Pop word when !rd_empty (1-cycle read latency)
    output wire [DATA_W-1:0] rd_data,
    output wire [USER_W-1:0] rd_user,
    output wire              rd_last,
    output wire              rd_valid,   // High for 1 cycle when rd_data is valid
    output wire              rd_empty    // FIFO has no words available

    // -------------------------------------------------------------------------
    // TODO (Post-CDC): Additional frame-level control ports?
    // Hint: You only know if an RX packet's CRC is valid at the very end of
    //       the frame. What happens to the bytes already pushed into this FIFO
    //       if the CRC fails, rx_er fires, or the Dest MAC does not match?
    // -------------------------------------------------------------------------
);

    // -------------------------------------------------------------------------
    // TODO: Async CDC FIFO RTL implementation (FF-based & SRAM-backed variants)
    //       Temporary stub tie-offs below allow top-level/wrapper compilation.
    // -------------------------------------------------------------------------
    assign wr_full  = 1'b0;
    assign rd_data  = {DATA_W{1'b0}};
    assign rd_user  = {USER_W{1'b0}};
    assign rd_last  = 1'b0;
    assign rd_valid = 1'b0;
    assign rd_empty = 1'b1;

endmodule
