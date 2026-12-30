`timescale 1ns/1ps
`default_nettype none

module tx_fsm #(
    parameter integer CRC_LATENCY     = 1,
    parameter integer MIN_FRAME_BYTES = 60,
    parameter integer MAX_FRAME_BYTES = 1518,
    parameter integer IPG_BYTES       = 12      // Inter-packet gap, in idle byte times
)(
    input  wire        tx_clk,
    input  wire        rst_n,
    input  wire        tx_en,                   // Transmit enable from the CSR block


    // TX FIFO read interface (synchronous read, 1-cycle latency)
    output reg         rd_en,
    input  wire [31:0] rd_data,
    input  wire [3:0]  rd_user,
    input  wire        rd_last,                 // Marks the last word (rd_user holds tkeep)
    input  wire        rd_valid,
    input  wire        rd_empty,


    // TX CRC engine interface
    output wire        tx_crc_init,
    output wire        tx_crc_en,
    output wire [7:0]  tx_crc_din,
    input  wire [31:0] tx_crc_out,

    // GMII transmit interface
    output reg  [7:0]  gmii_txd,
    output reg         gmii_tx_en,
    output reg         gmii_tx_er,

    // Transmit status signals
    output wire        tx_busy,                 // Level: high while the FSM is not in IDLE
    output reg         tx_done,                 // Pulse: the last FCS byte is on the output
    output reg         tx_er                    // Pulse: abort or rejected first word
);


    // FSM state encoding
    localparam [3:0] IDLE       = 4'd0,
                     FETCH      = 4'd1,
                     FETCH_WAIT = 4'd2,
                     PREAMBLE   = 4'd3,
                     SFD        = 4'd4,
                     DATA       = 4'd5,
                     PAD        = 4'd6,
                     FCS        = 4'd7,
                     IPG        = 4'd8,
                     ABORT      = 4'd9,
                     DRAIN      = 4'd10;

    localparam MAX_DATA_BYTES = MAX_FRAME_BYTES - 4;    // Frame limit without the 4 FCS bytes

    reg [3:0] state, next_state;


    // Two-word buffer: the word in transmission and one prefetched word
    reg [31:0] current_data, next_data;
    reg [3:0]  current_keep, next_keep;
    reg        current_last, next_last;
    reg        next_valid;

    reg [1:0]  lane;                            // Byte lane of current_data in transmission
    reg [15:0] byte_count;                      // Number of data and pad bytes
    reg [7:0]  count;                           // Number of cycles in the current state
    reg        last_seen;

    //----------------- Helper functions and signals -----------------

    /*
        Checks that the byte-enable (keep) value is legal.
        A word that is not last must have all 4 bytes valid (1111).
        The last word can be 0001, 0011, 0111 or 1111.
        The valid bytes must be contiguous from lane 0.
        Thus, a value such as 0101 is illegal.
    */
    function keep_ok;
        input [3:0] keep;
        input       last;

        begin
            if (last)
                keep_ok = (keep == 4'b0001) || (keep == 4'b0011) ||
                          (keep == 4'b0111) || (keep == 4'b1111);
            else
                keep_ok = (keep == 4'b1111);
        end
    endfunction


    /*
        Selects one FCS byte from the CRC result.
        Index 0 selects the least significant byte, which goes out first.
        Make sure that this order agrees with the CRC module.
    */
    function [7:0] fcs_byte;
        input [31:0] crc;
        input [1:0]  idx;

        begin
            case (idx)
                2'd0:    fcs_byte = crc[7:0];
                2'd1:    fcs_byte = crc[15:8];
                2'd2:    fcs_byte = crc[23:16];
                default: fcs_byte = crc[31:24];
            endcase
        end
    endfunction


    // Find the highest valid lane in the current word
    wire [1:0] top_lane = current_keep[3] ? 2'd3 :
                          current_keep[2] ? 2'd2 :
                          current_keep[1] ? 2'd1 : 2'd0;
    wire last_byte = current_last && (lane == top_lane);


    // Fault: the next word is necessary now, but it is missing or illegal
    wire boundary_fault = (lane == 2'd3) && !current_last &&
                          (!next_valid || !keep_ok(next_keep, next_last));

    // The current byte reaches the maximum data length
    wire oversize = (byte_count == MAX_DATA_BYTES - 1);


    //----------------------- State register -------------------------

    always @(posedge tx_clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end


    //---------------------- Next-state logic ------------------------

    always @(*) begin
        next_state = state;
        case (state)
            IDLE:
                if (tx_en && !rd_empty) next_state = FETCH;
            FETCH:
                next_state = FETCH_WAIT;
            FETCH_WAIT:
                if (rd_valid) begin
                    if (keep_ok(rd_user, rd_last)) next_state = PREAMBLE;
                    else if (rd_last)              next_state = IPG;    // Bad word was the only word
                    else                           next_state = DRAIN;  // Discard the rest of the frame
                end
            PREAMBLE:
                // Stay here for 7 cycles to send 7 preamble bytes
                if (count == 8'd6)
                    next_state = SFD;
            SFD:
                next_state = DATA;
            DATA:
                if (last_byte) begin
                    if (byte_count + 16'd1 < MIN_FRAME_BYTES)
                        next_state = PAD;
                    else
                        next_state = FCS;
                end else if (oversize || boundary_fault) begin
                    next_state = ABORT;
                end
            PAD:
                if (byte_count == MIN_FRAME_BYTES - 1)
                    next_state = FCS;
            FCS:
                if (count == 8'd3)
                    next_state = IPG;
            IPG:
                if (count == IPG_BYTES - 1)
                    next_state = IDLE;
            ABORT:
                next_state = DRAIN;
            DRAIN:
                if (last_seen) next_state = IPG;    // Wait here until the last word arrives
            default:
                next_state = IDLE;
        endcase
    end


    /*
        CRC control signals:
        tx_crc_init loads the initial value (seed) into the CRC engine.
        It is a one-cycle pulse during the SFD state.
        tx_crc_en tells the CRC engine to process tx_crc_din.
        It stays high for all data bytes and pad bytes.
    */
    assign tx_crc_init = (state == SFD);        // One-cycle pulse
    assign tx_crc_en   = (state == DATA) || (state == PAD);

    assign tx_crc_din  = (state == DATA) ? current_data[8*lane +: 8] : 8'h00;

    assign tx_busy     = (state != IDLE);


    //---------------- Output byte for each state --------------------
    reg       s0_en, s0_er, s0_fcs;
    reg [1:0] s0_idx;
    reg [7:0] s0_data;

    always @(*) begin
        s0_en   = 1'b0;
        s0_er   = 1'b0;
        s0_fcs  = 1'b0;
        s0_idx  = 2'd0;
        s0_data = 8'h00;

        case (state)
            PREAMBLE: begin
                s0_en   = 1'b1;
                s0_data = 8'h55;
            end
            SFD: begin
                s0_en   = 1'b1;
                s0_data = 8'hD5;
            end
            DATA: begin
                s0_en   = 1'b1;
                s0_data = current_data[8*lane +: 8];
            end
            PAD: begin
                s0_en = 1'b1;
            end
            FCS: begin
                s0_en  = 1'b1;
                s0_fcs = 1'b1;
                s0_idx = count[1:0];
            end
            ABORT: begin
                s0_en = 1'b1;
                s0_er = 1'b1;
            end
            default: begin
                s0_en   = 1'b0;
                s0_er   = 1'b0;
                s0_fcs  = 1'b0;
                s0_idx  = 2'd0;
                s0_data = 8'h00;
            end
        endcase
    end

    // Optional delay line to align the outputs with a slower CRC engine
    wire [12:0] s0_bus = {s0_en, s0_er, s0_fcs, s0_idx, s0_data};
    wire [12:0] p_bus;

    generate
        if (CRC_LATENCY <= 1) begin : g_no_delay
            assign p_bus = s0_bus;
        end else begin : g_delay
            reg [12:0] pipe [0:CRC_LATENCY-2];
            integer i;
            always @(posedge tx_clk or negedge rst_n) begin
                if (!rst_n) begin
                    for (i = 0; i <= CRC_LATENCY-2; i = i + 1)
                        pipe[i] <= 13'd0;
                end else begin
                    pipe[0] <= s0_bus;
                    for (i = 1; i <= CRC_LATENCY-2; i = i + 1)
                        pipe[i] <= pipe[i-1];
                end
            end
            assign p_bus = pipe[CRC_LATENCY-2];
        end
    endgenerate

    wire       p_en   = p_bus[12];
    wire       p_er   = p_bus[11];
    wire       p_fcs  = p_bus[10];
    wire [1:0] p_idx  = p_bus[9:8];
    wire [7:0] p_data = p_bus[7:0];

    wire reject_first = (state == FETCH_WAIT) && rd_valid &&
                        !keep_ok(rd_user, rd_last);     // First word has an illegal keep value

    //--------------- Datapath and output registers ------------------

    always @(posedge tx_clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_en        <= 1'b0;
            current_data <= 32'd0;
            current_keep <= 4'd0;
            current_last <= 1'b0;
            next_data    <= 32'd0;
            next_keep    <= 4'd0;
            next_valid   <= 1'b0;
            next_last    <= 1'b0;
            lane         <= 2'd0;
            byte_count   <= 16'd0;
            count        <= 8'd0;
            last_seen    <= 1'b0;
            gmii_txd     <= 8'h00;
            gmii_tx_en   <= 1'b0;
            gmii_tx_er   <= 1'b0;
            tx_done      <= 1'b0;
            tx_er        <= 1'b0;
        end else begin

            // Registered outputs
            gmii_txd   <= p_fcs ? fcs_byte(tx_crc_out, p_idx) : p_data;
            gmii_tx_en <= p_en;
            gmii_tx_er <= p_er;
            tx_done    <= p_fcs && (p_idx == 2'd3);
            tx_er      <= p_er || reject_first;

            /*
                State cycle counter.
                It goes to 0 when the state changes.
                Otherwise, it increases by 1 in each cycle.
            */
            count <= (next_state != state) ? 8'd0 : count + 8'd1;

            rd_en <= 1'b0;                      // Default: no read, so each request is a pulse

            if (rd_valid && rd_last)
                last_seen <= 1'b1;              // Remember that the FIFO gave the last word

            case (state)
                IDLE: begin
                    lane       <= 2'b0;
                    byte_count <= 16'd0;
                    next_valid <= 1'b0;
                    last_seen  <= 1'b0;
                    rd_en      <= (next_state == FETCH);
                end

                FETCH_WAIT: begin
                    if (rd_valid) begin
                        current_data <= rd_data;
                        current_keep <= rd_user;
                        current_last <= rd_last;
                    end
                end

                DATA: begin
                    byte_count <= byte_count + 16'd1;
                    lane       <= lane + 2'd1;

                    // Prefetch timing:
                    // request at lane 0 -> rd_valid at lane 2 -> word in use after lane 3
                    if (lane == 2'd0 && !current_last
                            && !next_valid && !rd_empty)
                        rd_en <= !rd_empty;

                    if (rd_valid) begin
                        next_data  <= rd_data;
                        next_keep  <= rd_user;
                        next_last  <= rd_last;
                        next_valid <= 1'b1;
                    end

                    if (lane == 2'd3 && !current_last && next_valid) begin
                        current_data <= next_data;
                        current_keep <= next_keep;
                        current_last <= next_last;
                        next_valid   <= 1'b0;
                    end
                end

                PAD:
                    byte_count <= byte_count + 16'd1;
                DRAIN:
                    if (!last_seen && !rd_en && !rd_valid && !rd_empty)
                        rd_en <= 1'b1;
                default: ;
            endcase
        end
    end
endmodule

`default_nettype wire