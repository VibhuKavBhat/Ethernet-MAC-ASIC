// =============================================================================
// Module      : async_rx_fifo
// Description : Black-box interface for the RX Asynchronous FIFO with
//               Store-and-Forward frame commit / rollback support
//               (rx_clk write domain -> axi_clk read domain).
//
// Timing & ASIC PD Notes:
//   - Write side uses a speculative write pointer during frame reception:
//       * Assert `wr_commit` for 1 cycle on valid EOF to publish the frame
//         to the read domain (`rd_clk`).
//       * Assert `wr_drop` for 1 cycle on bad CRC / filter mismatch / `rx_er` /
//         overflow to roll back the speculative pointer to the last commit.
//       * `wr_commit` and `wr_drop` are mutually exclusive.
//   - Read latency is 1-cycle synchronous (SRAM-friendly): asserting `rd_en`
//     when `!rd_empty` on posedge `rd_clk` produces valid `rd_data`/`rd_user`/
//     `rd_last` with `rd_valid = 1'b1` on the next posedge `rd_clk`.
//   - Keeping 1-cycle registered read outputs allows swapping between a
//     flip-flop memory array and a dual-port SRAM macro during ASIC PD.
// =============================================================================

module async_rx_fifo #(
    parameter int DATA_W = 32,  // Data width (e.g., 32 for AXI-Stream or 8 for byte-wide)
    parameter int USER_W = 4,   // Sideband width (e.g., tkeep[3:0])
    parameter int DEPTH  = 512  // Number of entries (power of 2; 512 x 32b = 2 KB)
) (
    // -------------------------------------------------------------------------
    // Write Domain (rx_clk)
    // -------------------------------------------------------------------------
    input  logic              wr_clk,
    input  logic              wr_rst_n,   // Active-low reset synchronized to wr_clk
    input  logic              wr_en,      // Speculatively push word when !wr_full
    input  logic [DATA_W-1:0] wr_data,
    input  logic [USER_W-1:0] wr_user,    // Sideband metadata (e.g., tkeep)
    input  logic              wr_last,    // End-of-frame marker (tlast)
    input  logic              wr_commit,  // 1-cycle pulse: publish speculative frame
    input  logic              wr_drop,    // 1-cycle pulse: roll back speculative frame
    output logic              wr_full,    // FIFO cannot accept more speculative words

    // -------------------------------------------------------------------------
    // Read Domain (axi_clk)
    // -------------------------------------------------------------------------
    input  logic              rd_clk,
    input  logic              rd_rst_n,   // Active-low reset synchronized to rd_clk
    input  logic              rd_en,      // Pop word when !rd_empty (1-cycle read latency)
    output logic [DATA_W-1:0] rd_data,
    output logic [USER_W-1:0] rd_user,
    output logic              rd_last,
    output logic              rd_valid,   // High for 1 cycle when rd_data is valid
    output logic              rd_empty    // No committed words available to read
);

    // -------------------------------------------------------------------------
    // TODO: Async CDC FIFO RTL implementation (FF-based & SRAM-backed variants)
    //       Temporary stub tie-offs below allow top-level/wrapper compilation.
    // -------------------------------------------------------------------------
    assign wr_full  = 1'b0;
    assign rd_data  = '0;
    assign rd_user  = '0;
    assign rd_last  = 1'b0;
    assign rd_valid = 1'b0;
    assign rd_empty = 1'b1;

endmodule
