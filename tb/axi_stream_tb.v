`timescale 1ns/1ps

module axi_stream_tb;
    parameter data_width=32, keep_width=data_width/8;

    reg clk=0, rst_n=0;

    //TX
    reg [data_width-1:0] s_axis_tx_tdata = 0;
    reg [keep_width-1:0] s_axis_tx_tkeep = 4'hF;
    reg s_axis_tx_tvalid = 0, s_axis_tx_tlast = 0, wr_full = 0;
    wire s_axis_tx_tready, wr_en, wr_last;
    wire [data_width-1:0] wr_data;
    wire [keep_width-1:0] wr_user;

    //RX
    wire [data_width-1:0] m_axis_rx_tdata;
    wire [keep_width-1:0] m_axis_rx_tkeep;
    wire m_axis_rx_tvalid, m_axis_rx_tlast;
    reg  m_axis_rx_tready = 0;

    reg [data_width-1:0] rd_data = 0;
    reg [keep_width-1:0] rd_user = 4'hF;
    reg rd_last = 0, rd_valid = 0, rd_empty = 1;
    wire rd_en;

    axi_stream #(.data_width(data_width), .keep_width(keep_width)) uut (
        .axi_clk(clk), .rst_n(rst_n),
        .s_axis_tx_tdata(s_axis_tx_tdata), .s_axis_tx_tkeep(s_axis_tx_tkeep),
        .s_axis_tx_tvalid(s_axis_tx_tvalid), .s_axis_tx_tready(s_axis_tx_tready),
        .s_axis_tx_tlast(s_axis_tx_tlast),
        .wr_full(wr_full), .wr_en(wr_en), .wr_data(wr_data), .wr_user(wr_user), .wr_last(wr_last),
        .m_axis_rx_tdata(m_axis_rx_tdata), .m_axis_rx_tkeep(m_axis_rx_tkeep),
        .m_axis_rx_tvalid(m_axis_rx_tvalid), .m_axis_rx_tready(m_axis_rx_tready), .m_axis_rx_tlast(m_axis_rx_tlast),
        .rd_data(rd_data), .rd_user(rd_user), .rd_last(rd_last),
        .rd_valid(rd_valid), .rd_empty(rd_empty), .rd_en(rd_en)
    );

    always #5 clk = ~clk;

        task tx_input(input [data_width-1:0] d, input v, input full);
        begin
            @(negedge clk);
            s_axis_tx_tdata = d; s_axis_tx_tvalid = v; wr_full = full;
            #1;
            $display("t=%0t TX valid=%b full=%b ready=%b wr_en=%b data=%h",
                     $time, v, full, s_axis_tx_tready, wr_en, wr_data);
            if (wr_en !== (v && !full)) $display("TX FAIL t=%0t", $time);
            @(posedge clk);
        end
    endtask


    task rx_input(input [data_width-1:0] d, input v, input rdy);
        begin
            @(negedge clk);
            rd_data = d; rd_valid = v; m_axis_rx_tready = rdy;
            @(posedge clk); #1;
            $display("t=%0t front_empty=%b ready=%b rd_valid=%b -> front_valid=%b skid_valid=%b out=%h",
                     $time, uut.front_empty, rdy, v, uut.front_valid, uut.skid_valid, m_axis_rx_tdata);
        end
    endtask

        initial begin

        repeat (2) @(posedge clk);
        rst_n = 1;

        //TX checks
        tx_input(32'h1, 1, 0); //pass
        tx_input(32'h2, 1, 1); //wr_full true so blocked
        tx_input(32'h0, 0, 0); //idle

        //RX checks
        rx_input(32'h0,  0, 0); //empty (no rd_valid)
        rx_input(32'h10, 1, 0); //load front
        rx_input(32'h20, 1, 0); //load skid, front stalled
        rx_input(32'h0,  0, 0); //hold
        rx_input(32'h30, 1, 1); //pop front, skid->front, rd->skid
        rx_input(32'h0,  0, 1); //pop front, skid->front
        rx_input(32'h0,  0, 1); //drain

        $finish;
    end

endmodule