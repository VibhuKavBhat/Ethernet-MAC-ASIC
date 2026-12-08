`timescale 1ns / 1ps

module tb_overlapping_seq;

    reg clk, rst, x;
    wire y;

    overlapping_seq uut (
        .clk(clk),
        .rst(rst),
        .x(x),
        .y(y)
    );

    always #5 clk = ~clk;

    initial
    begin
        
        clk = 0;
        rst = 1;
        x = 0;

        #10;
        rst = 0;

        
        @(negedge clk); x = 1;
        @(negedge clk); x = 0;
        @(negedge clk); x = 1;
        @(negedge clk); x = 0;
        @(negedge clk); x = 1;
        @(negedge clk); x = 0;

       
        @(negedge clk);

        #10;
        $finish;
    end

endmodule
