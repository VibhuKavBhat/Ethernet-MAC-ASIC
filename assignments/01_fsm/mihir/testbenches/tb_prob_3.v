`timescale 1ns / 1ps

module tb_prob_3;

    reg clk, rst, x;
    wire y;

    prob_3 uut (
        .clk(clk),
        .rst(rst),
        .x(x),
        .y(y)
    );

    always #5 clk = ~clk;

    initial begin
        clk = 0;
        rst = 1;
        x = 0;

        #20;
        rst = 0;

        @(negedge clk); x = 1;
        @(negedge clk); x = 1;
        @(negedge clk); x = 1;
        @(negedge clk); x = 1;
        @(negedge clk); x = 1;
        @(negedge clk); x = 1;
        @(negedge clk); x = 0;
        @(negedge clk); x = 1;
        @(negedge clk); x = 0;
        @(negedge clk); x = 0;
        @(negedge clk); x = 1;

        @(negedge clk);
        #20;
        $finish;
    end

endmodule
