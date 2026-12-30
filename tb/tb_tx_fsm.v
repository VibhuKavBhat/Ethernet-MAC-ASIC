`timescale 1ns / 1ps

// Self-checking testbench for tx_fsm.

//-------------------------------- CRC-32 model -----------------------------------------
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


//---------------------------------------- TX FIFO model --------------------------------
// TX FIFO model with 1-cycle read latency. Tasks write the data directly,
// so this testbench does not model the clock domain crossing.
module tx_fifo_model (
    input  wire        clk, rst_n, rd_en,
    output reg  [31:0] rd_data,
    output reg  [3:0]  rd_user,
    output reg         rd_last, rd_valid,
    output wire        rd_empty
);
    reg [36:0] mem [0:4095];
    integer wr = 0, rd = 0, bad_reads = 0;

    assign rd_empty = (wr == rd);

    task push(input [31:0] d, input [3:0] k, input l);
        begin
            mem[wr % 4096] = {l, k, d};
            wr = wr + 1;
        end
    endtask

    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            rd = wr;                       // Reset empties the FIFO
            rd_valid <= 0;
        end else if (rd_en && !rd_empty) begin
            {rd_last, rd_user, rd_data} <= mem[rd % 4096];
            rd_valid <= 1;
            rd = rd + 1;
        end else begin
            if (rd_en) bad_reads = bad_reads + 1;
            {rd_last, rd_user, rd_data} <= {37{1'bx}};   // Drive X to show any use of old data
            rd_valid <= 0;
        end
endmodule

//------------------------------------------ Testbench ----------------------------------
module tb_tx_fsm;
    localparam MIN_DATA = 60, MAX_DATA = 1514;

    reg tx_clk = 0, rst_n = 0, tx_en = 1;
    always #4 tx_clk = ~tx_clk;            // 125 MHz

    wire rd_en, rd_last, rd_valid, rd_empty;
    wire [31:0] rd_data, crc_out;
    wire [3:0]  rd_user;
    wire crc_init, crc_en, txc_en, txc_er, busy, done, err;
    wire [7:0] crc_din, txd;

    tx_fsm #(.CRC_LATENCY(1)) dut (
        .tx_clk(tx_clk), .rst_n(rst_n), .tx_en(tx_en),
        .rd_en(rd_en), .rd_data(rd_data), .rd_user(rd_user), .rd_last(rd_last),
        .rd_valid(rd_valid), .rd_empty(rd_empty),
        .tx_crc_init(crc_init), .tx_crc_en(crc_en), .tx_crc_din(crc_din),
        .tx_crc_out(crc_out),
        .gmii_txd(txd), .gmii_tx_en(txc_en), .gmii_tx_er(txc_er),
        .tx_busy(busy), .tx_done(done), .tx_er(err));

    crc32_model u_crc (
        .clk(tx_clk), .rst_n(rst_n), .crc_init(crc_init), .crc_en(crc_en),
        .crc_din(crc_din), .crc_out(crc_out));

    tx_fifo_model u_fifo (
        .clk(tx_clk), .rst_n(rst_n), .rd_en(rd_en), .rd_data(rd_data),
        .rd_user(rd_user), .rd_last(rd_last), .rd_valid(rd_valid),
        .rd_empty(rd_empty));

    // ------------------------------ Scoreboard -------------------------------
    // For each expected GMII frame, store its bytes, length and abort flag
    reg [7:0] exp_b [0:65535];
    integer   exp_len [0:127];
    reg       exp_abort [0:127];
    integer   exp_wr = 0, exp_rd = 0, n_exp = 0, n_got = 0;
    integer   errors = 0, n_done = 0, n_er = 0;
    integer   idx = 0, gap = 1000, min_gap = 1000;
    reg       in_frame = 0, done_q = 0, er_q = 0;

    task fail(input [8*64-1:0] msg);
        begin
            errors = errors + 1;
            if (errors <= 30) $display("FAIL @%0t: %0s", $time, msg);
        end
    endtask

    always @(negedge tx_clk) if (!rst_n) begin
        in_frame = 0; idx = 0; gap = 1000;
    end else begin
        if (done) n_done = n_done + 1;
        if (err)  n_er   = n_er + 1;
        if (crc_init && crc_en) fail("crc init and en together");

        if (txc_en) begin
            if (!in_frame) begin
                if (gap < 12) fail("IPG shorter than 12");
                if (gap < min_gap) min_gap = gap;
                in_frame = 1; idx = 0;
                if (n_got >= n_exp) fail("unexpected frame on GMII");
            end else if (done_q) fail("tx_done before last byte");
            if (n_got < n_exp) begin
                if (idx >= exp_len[n_got]) fail("frame too long");
                else begin
                    if (txd !== exp_b[exp_rd + idx]) fail("wrong byte on gmii_txd");
                    if (txc_er !== (exp_abort[n_got] && idx == exp_len[n_got]-1))
                        fail("gmii_tx_er wrong");
                end
            end
            idx    = idx + 1;
            done_q = done;
            er_q   = err;
            gap    = 0;
        end else begin
            if (txd !== 8'h00)    fail("gmii_txd not 0 while idle");
            if (txc_er !== 1'b0)  fail("gmii_tx_er high while idle");
            if (done !== 1'b0)    fail("tx_done outside frame");
            if (in_frame && n_got < n_exp) begin
                if (idx !== exp_len[n_got]) fail("wrong frame length");
                if (exp_abort[n_got]) begin
                    if (done_q || !er_q) fail("abort status wrong");
                end else if (!done_q) fail("tx_done missing on last byte");
                exp_rd = exp_rd + exp_len[n_got];
                n_got  = n_got + 1;
            end
            in_frame = 0;
            gap      = gap + 1;
        end
    end

    // -------------------------------- Driver ---------------------------------
    reg [7:0] pkt [0:4095];

    task make(input integer len);
        integer i;
        for (i = 0; i < len; i = i + 1) pkt[i] = $random;
    endtask

    // Push words 'first' to 'last' of a packet with len bytes.
    // bad_word and bad_keep corrupt one word. pace is the number of clocks per push.
    task push_words(input integer len, input integer first, input integer last,
                    input integer bad_word, input [3:0] bad_keep, input integer pace);
        integer w, j, nw;
        reg [31:0] d;
        reg [3:0]  k;
        begin
            nw = (len + 3) / 4;
            for (w = first; w <= last && w < nw; w = w + 1) begin
                @(negedge tx_clk);
                for (j = 0; j < 4; j = j + 1) begin
                    k[j]        = (4*w + j < len);
                    d[8*j +: 8] = k[j] ? pkt[4*w + j] : 8'hEE;
                end
                if (w == bad_word) k = bad_keep;
                u_fifo.push(d, k, w == nw - 1);
                if (pace > 1) repeat (pace - 1) @(negedge tx_clk);
            end
        end
    endtask

    task put_exp(input [7:0] b);
        begin
            exp_b[exp_wr] = b;
            exp_wr = exp_wr + 1;
        end
    endtask

    // Expected complete frame: preamble, SFD, data, pad, FCS
    task expect_good(input integer len);
        integer i, b, n, start;
        reg [31:0] c;
        reg [7:0]  d;
        begin
            start = exp_wr;
            for (i = 0; i < 7; i = i + 1) put_exp(8'h55);
            put_exp(8'hD5);
            n = (len < MIN_DATA) ? MIN_DATA : len;
            c = 32'hFFFFFFFF;
            for (i = 0; i < n; i = i + 1) begin
                d = (i < len) ? pkt[i] : 8'h00;
                put_exp(d);
                c = c ^ {24'd0, d};
                for (b = 0; b < 8; b = b + 1)
                    c = c[0] ? (c >> 1) ^ 32'hEDB88320 : c >> 1;
            end
            c = ~c;
            for (i = 0; i < 4; i = i + 1) put_exp(c[8*i +: 8]);
            exp_len[n_exp]   = exp_wr - start;
            exp_abort[n_exp] = 0;
            n_exp = n_exp + 1;
        end
    endtask

    // Expected aborted frame: preamble, SFD, n data bytes, one error byte
    task expect_abort(input integer n);
        integer i, start;
        begin
            start = exp_wr;
            for (i = 0; i < 7; i = i + 1) put_exp(8'h55);
            put_exp(8'hD5);
            for (i = 0; i < n; i = i + 1) put_exp(pkt[i]);
            put_exp(8'h00);
            exp_len[n_exp]   = exp_wr - start;
            exp_abort[n_exp] = 1;
            n_exp = n_exp + 1;
        end
    endtask

    integer d0, e0, errs0;
    task mark; begin d0 = n_done; e0 = n_er; errs0 = errors; end endtask

    task check(input [8*40-1:0] name, input integer dd, input integer de);
        integer t;
        begin
            t = 0;
            repeat (4) @(negedge tx_clk);
            while ((busy || (tx_en && !rd_empty) || txc_en) && t < 8000) begin
                @(negedge tx_clk);
                t = t + 1;
            end
            repeat (20) @(negedge tx_clk);
            if (t >= 8000)            fail("FSM never returned to idle");
            if (n_got !== n_exp)      fail("expected frame not sent");
            if (n_done - d0 !== dd)   fail("wrong tx_done count");
            if (n_er - e0 !== de)     fail("wrong tx_er count");
            if (!rd_empty)            fail("words left in FIFO");
            if (u_fifo.bad_reads)     fail("read while empty");
            $display("%s  %0s", (errors == errs0) ? "ok  " : "BAD ", name);
            mark;
        end
    endtask

    // Queue a full packet. The DUT must send it without errors.
    task good(input integer len);
        begin
            make(len);
            expect_good(len);
            push_words(len, 0, 9999, -1, 0, 1);
        end
    endtask

    // Queue a packet that is longer than the limit
    task too_long(input integer len);
        begin
            make(len);
            expect_abort(MAX_DATA);
            push_words(len, 0, 9999, -1, 0, 1);
        end
    endtask

    // Empty the FIFO after 'have' words, then send the other words after the abort
    task underflow(input integer len, input integer have);
        begin
            make(len);
            expect_abort(4*have);
            push_words(len, 0, have - 1, -1, 0, 1);
            wait (err);
            repeat (30) @(negedge tx_clk);
            if (!busy) fail("left DRAIN before last word");
            push_words(len, have, 9999, -1, 0, 3);
        end
    endtask

    integer i;
    initial begin
        repeat (5) @(negedge tx_clk);
        rst_n = 1;
        repeat (5) @(negedge tx_clk);
        mark;

        good(60);                       check("60 bytes, no pad", 1, 0);
        good(1);                        check("1 byte, maximum pad", 1, 0);
        good(14);                       check("14 bytes, padded", 1, 0);
        good(59);                       check("59 bytes, 1 pad byte", 1, 0);
        for (i = 61; i <= 64; i = i + 1) good(i);
        check("all TKEEP residues, back-to-back", 4, 0);
        good(MAX_DATA);                 check("maximum, 1514 bytes", 1, 0);

        make(400); expect_good(400);
        push_words(400, 0, 9999, -1, 0, 4);
        check("writer at line rate (1 word/4 clk)", 1, 0);

        too_long(1515);                 check("oversize by 1", 0, 1);
        too_long(1518);                 check("oversize, 1518 data bytes", 0, 1);
        too_long(1700);                 check("oversize, long drain", 0, 1);

        underflow(100, 1);              check("underflow after 1 word", 0, 1);
        underflow(200, 20);             check("underflow mid-frame", 0, 1);

        make(64); push_words(64, 0, 9999, 0, 4'b0101, 1);
        check("bad keep, first word", 0, 1);
        make(3);  push_words(3, 0, 0, 0, 4'b0000, 1);
        check("zero keep, only word", 0, 1);
        make(64); expect_abort(20); push_words(64, 0, 9999, 5, 4'b0111, 1);
        check("partial keep, middle word", 0, 1);
        make(64); expect_abort(60); push_words(64, 0, 9999, 15, 4'b0101, 1);
        check("bad keep, last word", 0, 1);

        underflow(80, 3); good(80);     check("good frame right after abort", 1, 1);

        tx_en = 0;
        good(64);
        repeat (50) @(negedge tx_clk);
        if (busy || txc_en) fail("transmitted while tx_en low");
        tx_en = 1;
        check("tx_en low holds frame", 1, 0);

        good(100);
        repeat (30) @(negedge tx_clk);
        tx_en = 0;
        repeat (200) @(negedge tx_clk);
        check("tx_en dropped mid-frame", 1, 0);
        tx_en = 1;

        good(200);
        repeat (20) @(negedge tx_clk);
        rst_n = 0;
        n_exp = n_got; exp_wr = exp_rd;          // Remove the interrupted frame from the scoreboard
        repeat (3) @(negedge tx_clk);
        if (txc_en || txc_er || busy) fail("outputs not reset");
        rst_n = 1;
        check("reset mid-frame", 0, 0);
        good(64);                       check("recovery after reset", 1, 0);

        if (errors == 0)
            $display("PASS (%0d frames, min IPG %0d)", n_got, min_gap);
        else
            $display("FAIL: %0d errors", errors);
        $finish;
    end

    initial begin #2000000; $display("FAIL: timeout"); $finish; end
endmodule