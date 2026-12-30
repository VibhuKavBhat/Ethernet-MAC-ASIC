`timescale 1ns / 1ps

// Self-checking testbench for rx_fsm.
// Add the project file rx_address_filter.v to the compile.

// Reference model of the CRC-32 engine (one byte per clock)
module crc32_model (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        crc_init,
    input  wire        crc_en,
    input  wire [7:0]  crc_din,
    output wire [31:0] crc_out
);



    localparam [31:0] CRC_INIT = 32'hFFFFFFFF; /* CRC-32 seed value.
    Each frame must start from this value. The engine can load it during
    the inter-packet gap. */

    reg [31:0] crc_reg;         // Stores the CRC state between input bytes


    wire [31:0] crc_next;       // Next CRC state, from crc_reg and crc_din (combinational)

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            crc_reg <= CRC_INIT;
        else if (crc_init)
            crc_reg <= CRC_INIT;
        else if (crc_en)
            crc_reg <= crc_next;
    end

    localparam [31:0] CRC_POLY = 32'hEDB88320;  // Ethernet CRC-32 polynomial, bit-reflected

    wire [31:0] bit_state [0:8];

    genvar i;

    assign bit_state[0] = crc_reg;  // Start value for the 8 single-bit steps

    generate
        for (i = 0; i < 8; i = i + 1) begin : gen_crc_bit
            wire feedback;

            assign feedback = bit_state[i][0] ^ crc_din[i];
            assign bit_state[i + 1] = (bit_state[i] >> 1) ^
                                      (feedback ? CRC_POLY : 32'h00000000);
        end
    endgenerate

    assign crc_next = bit_state[8];     // Result after all 8 bits of the input byte


    assign crc_out = ~crc_reg;          // Invert the state to get the final CRC

endmodule

// FIFO model with speculative and committed write pointers, and 1-cycle read.
// It has no clock synchronizers, so this testbench does not verify CDC.
module rx_fifo_model #(parameter DEPTH = 512) (
    input  wire        wr_clk, rst_n, wr_en, wr_last, wr_commit, wr_abort,
    input  wire [31:0] wr_data,
    input  wire [3:0]  wr_user,
    input  wire        block_last,      // Test hook: reject the last word
    output wire        wr_full,
    input  wire        rd_clk, rd_en,
    output reg  [31:0] rd_data,
    output reg  [3:0]  rd_user,
    output reg         rd_last, rd_valid,
    output wire        rd_empty
);
    reg [36:0] mem [0:DEPTH-1];
    integer spec = 0, com = 0, rd = 0;

    reg full_r = 0;
    always @(negedge wr_clk) full_r <= (spec - rd) >= DEPTH;
    assign wr_full  = full_r || (block_last && wr_last);
    assign rd_empty = (rd == com);

    always @(posedge wr_clk or negedge rst_n)
        if (!rst_n) begin
            spec <= 0; com <= 0;
        end else if (wr_abort) begin
            spec <= com;
        end else begin
            if (wr_en && !wr_full) begin
                mem[spec % DEPTH] <= {wr_last, wr_user, wr_data};
                spec <= spec + 1;
            end
            if (wr_commit) com <= spec;
        end

    always @(posedge rd_clk or negedge rst_n)
        if (!rst_n) begin
            rd <= 0; rd_valid <= 0;
        end else begin
            rd_valid <= rd_en && !rd_empty;
            if (rd_en && !rd_empty) begin
                {rd_last, rd_user, rd_data} <= mem[rd % DEPTH];
                rd <= rd + 1;
            end
        end
endmodule

module tb_rx_fsm;
    parameter CRC_LATENCY = 1;
    localparam [47:0] MY_MAC = 48'h02_11_22_33_44_55;

    // Fault types that send() can inject
    localparam OK = 0, BAD_CRC = 1, RX_ER = 2, BAD_PRE = 3, BAD_SFD = 4,
               SHORT_PRE = 5, LONG_PRE = 6;

    reg rx_clk = 0, axi_clk = 0, rst_n = 0, rx_en = 1;
    reg [7:0] rxd = 0;
    reg dv = 0, er = 0, stall = 0, block_last = 0;

    always #4 rx_clk  = ~rx_clk;        // 125 MHz
    always #7 axi_clk = ~axi_clk;       // Read clock, asynchronous to rx_clk

    wire wr_en, wr_last, wr_commit, wr_abort, wr_full;
    wire [31:0] wr_data, crc_out, rd_data;
    wire [3:0]  wr_user, rd_user;
    wire crc_init, crc_en, busy, done, rx_er_o, rd_last, rd_valid, rd_empty;
    wire [7:0] crc_din;
    wire rd_en = !stall && !rd_empty;

    rx_fsm #(.CRC_LATENCY(CRC_LATENCY)) dut (
        .rx_clk(rx_clk), .rst_n(rst_n), .rx_en(rx_en), .cfg_mac_addr(MY_MAC),
        .gmii_rxd(rxd), .gmii_rx_dv(dv), .gmii_rx_er(er),
        .wr_en(wr_en), .wr_data(wr_data), .wr_user(wr_user), .wr_last(wr_last),
        .wr_commit(wr_commit), .wr_abort(wr_abort), .wr_full(wr_full),
        .rx_crc_init(crc_init), .rx_crc_en(crc_en), .rx_crc_din(crc_din),
        .rx_crc_out(crc_out),
        .rx_busy(busy), .rx_done(done), .rx_er(rx_er_o));

    crc32_model u_crc (
        .clk      (rx_clk),
        .rst_n    (rst_n),
        .crc_init (crc_init),
        .crc_en   (crc_en),
        .crc_din  (crc_din),
        .crc_out  (crc_out)
    );

    rx_fifo_model u_fifo (
        .wr_clk(rx_clk), .rst_n(rst_n), .wr_en(wr_en), .wr_last(wr_last),
        .wr_commit(wr_commit), .wr_abort(wr_abort), .wr_data(wr_data),
        .wr_user(wr_user), .block_last(block_last), .wr_full(wr_full),
        .rd_clk(axi_clk), .rd_en(rd_en), .rd_data(rd_data), .rd_user(rd_user),
        .rd_last(rd_last), .rd_valid(rd_valid), .rd_empty(rd_empty));

    // ------------------------------ Scoreboard -------------------------------
    reg [7:0] exp_bytes [0:65535];
    integer   exp_len [0:255];
    integer   exp_wr = 0, exp_rd = 0, n_exp = 0, n_got = 0;
    integer   got_len = 0, errors = 0, n_done = 0, n_er = 0, n_words = 0;

    task fail(input [8*64-1:0] msg);
        begin
            errors = errors + 1;
            $display("FAIL @%0t: %0s", $time, msg);
        end
    endtask

    integer k;
    reg [3:0] keep_q;
    always @(negedge axi_clk) if (rd_valid) begin
        if (n_got >= n_exp) fail("unexpected data visible on read side");
        else begin
            keep_q = rd_user;
            if (!rd_last && keep_q !== 4'hF) fail("partial keep before last");
            if (keep_q !== 4'h1 && keep_q !== 4'h3 && keep_q !== 4'h7 && keep_q !== 4'hF)
                fail("illegal keep");
            for (k = 0; k < 4; k = k + 1)
                if (keep_q[k]) begin
                    if (rd_data[8*k +: 8] !== exp_bytes[exp_rd]) fail("data mismatch");
                    exp_rd  = exp_rd + 1;
                    got_len = got_len + 1;
                end
            if (rd_last) begin
                if (got_len !== exp_len[n_got]) fail("packet length mismatch");
                n_got   = n_got + 1;
                got_len = 0;
            end
        end
    end

    always @(negedge rx_clk) if (rst_n) begin
        if (done)    n_done = n_done + 1;
        if (rx_er_o) n_er   = n_er + 1;
        if (wr_en && !wr_full)          n_words = n_words + 1;
        if (wr_en && (wr_commit || wr_abort)) fail("write overlaps commit/abort");
        if (done !== wr_commit)         fail("rx_done differs from wr_commit");
        if (crc_init && crc_en)         fail("crc init and en together");
    end

    // -------------------------------- Driver ---------------------------------
    reg [7:0] frame [0:2047];

    function [31:0] fcs_of(input integer n);
        integer i, b;
        reg [31:0] c;
        begin
            c = 32'hFFFFFFFF;
            for (i = 0; i < n; i = i + 1) begin
                c = c ^ {24'd0, frame[i]};
                for (b = 0; b < 8; b = b + 1)
                    c = c[0] ? (c >> 1) ^ 32'hEDB88320 : c >> 1;
            end
            fcs_of = ~c;
        end
    endfunction

    task put(input [7:0] d, input v, input e);
        begin
            @(negedge rx_clk);
            rxd = d; dv = v; er = e;
        end
    endtask

    // len includes the FCS. er_at is the byte index after the SFD for rx_er.
    task send(input integer len, input [47:0] dst, input integer fault,
              input integer er_at, input integer ipg);
        integer i, npre;
        reg [31:0] f;
        begin
            for (i = 0; i < len - 4; i = i + 1) frame[i] = $random;
            for (i = 0; i < 6; i = i + 1)       frame[i] = dst[47 - 8*i -: 8];
            f = fcs_of(len - 4);
            if (fault == BAD_CRC) f[9] = ~f[9];
            for (i = 0; i < 4; i = i + 1) frame[len-4+i] = f[8*i +: 8];

            npre = (fault == SHORT_PRE) ? 6 : (fault == LONG_PRE) ? 8 : 7;
            for (i = 0; i < npre; i = i + 1)
                put((fault == BAD_PRE && i == 3) ? 8'h54 : 8'h55, 1, 0);
            put((fault == BAD_SFD) ? 8'hD4 : 8'hD5, 1, 0);
            for (i = 0; i < len; i = i + 1)
                put(frame[i], 1, fault == RX_ER && i == er_at);
            for (i = 0; i < ipg; i = i + 1) put(0, 0, 0);
        end
    endtask

    task expect_frame(input integer len);     // Call immediately after send()
        integer i;
        begin
            for (i = 0; i < len - 4; i = i + 1) begin
                exp_bytes[exp_wr] = frame[i];
                exp_wr = exp_wr + 1;
            end
            exp_len[n_exp] = len - 4;
            n_exp = n_exp + 1;
        end
    endtask

    // Queue the expected frame during send(), so that the reader finds it
    task good(input integer len, input integer ipg);
        begin
            fork
                send(len, MY_MAC, OK, -1, ipg);
                begin
                    repeat (10) @(negedge rx_clk);
                    expect_frame(len);
                end
            join
        end
    endtask

    integer d0, e0;
    task mark; begin d0 = n_done; e0 = n_er; end endtask

    task check(input [8*40-1:0] name, input integer dd, input integer de);
        integer errs0;
        begin
            errs0 = errors;
            repeat (40) @(negedge rx_clk);
            if (!stall) begin
                repeat (600) @(negedge axi_clk);
                if (n_got !== n_exp) fail("committed packet not read");
            end
            if (n_done - d0 !== dd) fail("wrong rx_done count");
            if (n_er - e0 !== de)   fail("wrong rx_er count");
            if (u_fifo.spec !== u_fifo.com) fail("speculative words left behind");
            if (busy !== 1'b0)      fail("FSM not idle");
            $display("%s  %0s", (errors == errs0) ? "ok  " : "BAD ", name);
            mark;
        end
    endtask

    integer i, w0;
    initial begin
        repeat (5) @(negedge rx_clk);
        rst_n = 1;
        repeat (5) @(negedge rx_clk);
        mark;

        good(64, 12);                         check("min frame, unicast match", 1, 0);
        good(1518, 12);                       check("max frame", 1, 0);
        for (i = 65; i <= 68; i = i + 1) good(i, 12);
        check("all TKEEP residues", 4, 0);

        w0 = n_words;
        send(200, 48'h02_AA_BB_CC_DD_EE, OK, -1, 12);
        check("rejected MAC (silent)", 0, 0);
        if (n_words !== w0) fail("filtered frame was written");

        w0 = n_words;
        send(300, MY_MAC, BAD_CRC, -1, 12);   check("bad FCS, rollback", 0, 1);
        if (n_words == w0) fail("no speculative write happened");

        send(100, MY_MAC, RX_ER, 2, 12);      check("rx_er in address", 0, 1);
        send(100, MY_MAC, RX_ER, 60, 12);     check("rx_er mid-frame", 0, 1);
        send(100, MY_MAC, RX_ER, 99, 12);     check("rx_er on last FCS byte", 0, 1);
        send(100, MY_MAC, BAD_PRE, -1, 12);   check("bad preamble byte", 0, 1);
        send(100, MY_MAC, BAD_SFD, -1, 12);   check("bad SFD", 0, 1);
        send(100, MY_MAC, SHORT_PRE, -1, 12); check("6-byte preamble", 0, 1);
        send(100, MY_MAC, LONG_PRE, -1, 12);  check("8-byte preamble", 0, 1);
        send(63, MY_MAC, OK, -1, 12);         check("runt, 63 bytes", 0, 1);
        send(1519, MY_MAC, OK, -1, 12);       check("oversize, 1519 bytes", 0, 1);
        send(10, MY_MAC, OK, -1, 12);         check("runt, 10 bytes", 0, 1);

        good(64, 12); good(70, 12); good(1518, 12);
        check("back-to-back, 12-byte IPG", 3, 0);

        send(128, MY_MAC, BAD_CRC, -1, 12); good(128, 12);
        check("good frame right after bad", 1, 1);

        // FIFO full: the first packet stays unread, so the second one overflows
        stall = 1;
        good(1518, 12);
        send(1518, MY_MAC, OK, -1, 12);
        check("overflow mid-frame", 1, 1);
        if (n_got == n_exp) fail("committed packet should still be queued");
        stall = 0;
        check("committed packet survives rollback", 0, 0);

        block_last = 1;
        send(90, MY_MAC, OK, -1, 12);         check("FIFO refuses final word", 0, 1);
        block_last = 0;

        rx_en = 0;
        send(100, MY_MAC, OK, -1, 12);        check("rx_en low", 0, 0);
        fork
            send(100, MY_MAC, OK, -1, 12);
            begin repeat (30) @(negedge rx_clk); rx_en = 1; end
        join
        check("rx_en raised mid-frame", 0, 0);

        fork
            send(200, MY_MAC, OK, -1, 12);
            begin
                repeat (80) @(negedge rx_clk); rst_n = 0;
                repeat (3)  @(negedge rx_clk); rst_n = 1;
            end
        join
        check("reset mid-frame", 0, 0);
        good(64, 12);                         check("recovery after reset", 1, 0);

        if (errors == 0) $display("PASS (CRC_LATENCY=%0d, %0d packets read)", CRC_LATENCY, n_got);
        else             $display("FAIL: %0d errors", errors);
        $finish;
    end

    initial begin #2000000; $display("FAIL: timeout"); $finish; end
endmodule