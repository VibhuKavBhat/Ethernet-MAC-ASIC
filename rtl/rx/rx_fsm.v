`timescale 1ns / 1ps
`default_nettype none


// RX FIFO needs wr_commit and wr_abort on async_rx_fifo
//   - wr_commit (1 cycle): publish every accepted word to the read side.
//   - wr_abort  (1 cycle): speculative pointer <= committed pointer.

module rx_fsm #(
    parameter integer CRC_LATENCY     = 1,
    parameter integer MIN_FRAME_BYTES = 64,     // includes FCS
    parameter integer MAX_FRAME_BYTES = 1518    // includes FCS
)(
    input  wire        rx_clk,
    input  wire        rst_n,
    input  wire        rx_en,
    input  wire [47:0] cfg_mac_addr,

    // GMII receive
    input  wire [7:0]  gmii_rxd,
    input  wire        gmii_rx_dv,
    input  wire        gmii_rx_er,

    // RX FIFO write side
    output reg         wr_en,
    output reg  [31:0] wr_data,      // first byte in [7:0]
    output reg  [3:0]  wr_user,      // TKEEP
    output reg         wr_last,
    output reg         wr_commit,    // wr_commit and wr_abort have to be added to the rx fifo
    output reg         wr_abort,     
    input  wire        wr_full,

    // CRC engine
    output wire        rx_crc_init,
    output wire        rx_crc_en,
    output wire [7:0]  rx_crc_din,
    input  wire [31:0] rx_crc_out,

    // Status
    output wire        rx_busy,
    output reg         rx_done,
    output reg         rx_er
);

    localparam [2:0] IDLE     = 3'd0,
                     PREAMBLE = 3'd1,
                     RECEIVE  = 3'd2,
                     CRC_WAIT = 3'd3,
                     FLUSH    = 3'd4,   // final word is on the FIFO bus
                     COMMIT   = 3'd5,   // wr_commit is high
                     DROP     = 3'd6;

    localparam [7:0]  SFD_BYTE  = 8'hD5,
                      PRE_BYTE  = 8'h55;
    localparam [3:0]  LAST_WAIT = CRC_LATENCY[3:0] - 4'd1;
    localparam [10:0] MIN_BYTES = MIN_FRAME_BYTES[10:0],
                      MAX_BYTES = MAX_FRAME_BYTES[10:0];

    reg [2:0]  state, next_state;
    reg        dv_q;
    reg [2:0]  pre_count;    // preamble bytes seen after the first one
    reg [10:0] byte_count;   // bytes after SFD, including FCS
    reg [3:0]  wait_count;
    reg [47:0] dest_mac;
    reg [31:0] fcs_dl;       // 4-byte delay line, oldest byte in [31:24]
    reg [31:0] pk_data;      // word being packed
    reg [2:0]  pk_count;     // valid bytes in pk_data (0..4)
    reg        bad;          // this cycle rejects the current frame

    wire addr_match;

    rx_address_filter u_address_filter (
        .dest_mac     (dest_mac),
        .cfg_mac_addr (cfg_mac_addr),
        .addr_match   (addr_match)
    );

    function [3:0] keep_of;
        input [2:0] n;
        case (n)
            3'd1:    keep_of = 4'b0001;
            3'd2:    keep_of = 4'b0011;
            3'd3:    keep_of = 4'b0111;
            default: keep_of = 4'b1111;
        endcase
    endfunction

    // ------------------------------ Conditions -------------------------------
    wire frame_start = gmii_rx_dv && !dv_q && rx_en;
    wire addr_reject = (byte_count >= 11'd6) && !addr_match;
    wire over_len    = (byte_count == MAX_BYTES);
    wire refused     = wr_en && wr_full;

    // First FCS byte received is the least significant byte of the CRC
    wire [31:0] rx_fcs = {fcs_dl[7:0], fcs_dl[15:8], fcs_dl[23:16], fcs_dl[31:24]};

    wire crc_ready = (wait_count == LAST_WAIT);
    wire frame_ok  = (byte_count >= MIN_BYTES) && addr_match && (rx_fcs == rx_crc_out);

    // A new frame arrived while the previous one was still being checked
    wire lost_frame = frame_start && (state == CRC_WAIT || state == FLUSH);

    // ---------------------------- Next-state logic ---------------------------
    always @(*) begin
        next_state = state;
        bad        = 1'b0;

        case (state)
            IDLE, COMMIT: begin
                next_state = IDLE;
                if (frame_start) begin
                    if (!gmii_rx_er && gmii_rxd == PRE_BYTE) begin
                        next_state = PREAMBLE;
                    end else begin
                        next_state = DROP;
                        bad        = 1'b1;
                    end
                end
            end

            PREAMBLE:
                if (!gmii_rx_dv) begin
                    next_state = IDLE;
                    bad        = 1'b1;
                end else if (gmii_rx_er ||
                             gmii_rxd != ((pre_count == 3'd6) ? SFD_BYTE : PRE_BYTE)) begin
                    next_state = DROP;
                    bad        = 1'b1;
                end else if (pre_count == 3'd6) begin
                    next_state = RECEIVE;
                end

            RECEIVE:
                if (addr_reject) begin                 // silent filter
                    next_state = gmii_rx_dv ? DROP : IDLE;
                end else if (refused || (gmii_rx_dv && (gmii_rx_er || over_len))) begin
                    next_state = gmii_rx_dv ? DROP : IDLE;
                    bad        = 1'b1;
                end else if (!gmii_rx_dv) begin
                    next_state = CRC_WAIT;
                end

            CRC_WAIT:
                if (crc_ready) begin
                    if (frame_ok) begin
                        next_state = FLUSH;
                    end else begin
                        next_state = gmii_rx_dv ? DROP : IDLE;
                        bad        = 1'b1;
                    end
                end

            FLUSH:
                if (refused) begin
                    next_state = gmii_rx_dv ? DROP : IDLE;
                    bad        = 1'b1;
                end else begin
                    next_state = COMMIT;               // final word accepted
                end

            DROP:
                if (!gmii_rx_dv)
                    next_state = IDLE;

            default:
                next_state = IDLE;
        endcase
    end

    // A byte enters the delay line; the oldest one leaves once the line is full
    wire take      = (state == RECEIVE) && (next_state == RECEIVE);
    wire byte_exit = take && (byte_count >= 11'd4);

    assign rx_crc_init = (state == PREAMBLE) && (next_state == RECEIVE);
    assign rx_crc_en   = byte_exit;
    assign rx_crc_din  = fcs_dl[31:24];
    assign rx_busy     = (state != IDLE);

    // ----------------------------- State register ----------------------------
    always @(posedge rx_clk or negedge rst_n) begin
        if (!rst_n) state <= IDLE;
        else        state <= next_state;
    end

    // ------------------------- Datapath and outputs --------------------------
    always @(posedge rx_clk or negedge rst_n) begin
        if (!rst_n) begin
            dv_q       <= 1'b1;     // ignore a frame already in progress
            pre_count  <= 3'd0;
            byte_count <= 11'd0;
            wait_count <= 4'd0;
            dest_mac   <= 48'd0;
            fcs_dl     <= 32'd0;
            pk_data    <= 32'd0;
            pk_count   <= 3'd0;
            wr_en      <= 1'b0;
            wr_data    <= 32'd0;
            wr_user    <= 4'd0;
            wr_last    <= 1'b0;
            wr_commit  <= 1'b0;
            wr_abort   <= 1'b0;
            rx_done    <= 1'b0;
            rx_er      <= 1'b0;
        end else begin
            dv_q      <= gmii_rx_dv;
            wr_en     <= 1'b0;
            wr_last   <= 1'b0;
            wr_commit <= (state == FLUSH) && (next_state == COMMIT);
            rx_done   <= (state == FLUSH) && (next_state == COMMIT);
            wr_abort  <= bad;
            rx_er     <= bad || lost_frame;

            pre_count  <= (state == PREAMBLE) ? pre_count + 3'd1 : 3'd0;
            wait_count <= (state == CRC_WAIT) ? wait_count + 4'd1 : 4'd0;

            if (state == PREAMBLE) begin            // clear per-frame data
                byte_count <= 11'd0;
                dest_mac   <= 48'd0;
                fcs_dl     <= 32'd0;
                pk_data    <= 32'd0;
                pk_count   <= 3'd0;
            end

            if (take) begin
                fcs_dl     <= {fcs_dl[23:0], gmii_rxd};
                byte_count <= byte_count + 11'd1;
                if (byte_count < 11'd6)
                    dest_mac <= {dest_mac[39:0], gmii_rxd};
            end

            // A full word is written only when a further byte exists, so the
            // final word is always still here to be sent with wr_last.
            if (byte_exit) begin
                if (pk_count == 3'd4) begin
                    wr_en    <= 1'b1;
                    wr_data  <= pk_data;
                    wr_user  <= 4'b1111;
                    pk_data  <= {24'd0, fcs_dl[31:24]};
                    pk_count <= 3'd1;
                end else begin
                    pk_data[{pk_count[1:0], 3'b000} +: 8] <= fcs_dl[31:24];
                    pk_count <= pk_count + 3'd1;
                end
            end

            if (state == CRC_WAIT && next_state == FLUSH) begin
                wr_en   <= 1'b1;
                wr_data <= pk_data;
                wr_user <= keep_of(pk_count);
                wr_last <= 1'b1;
            end
        end
    end

    // synthesis translate_off
    initial
        if (CRC_LATENCY < 1 || CRC_LATENCY > 8 || MAX_FRAME_BYTES > 2047) begin
            $display("FAIL: rx_fsm parameter out of range");
            $finish;
        end
    // synthesis translate_on

endmodule
`default_nettype wire