`timescale 1ns / 1ps

module tb_short_length_variations;

    reg clk, rst, x;
    wire y;

    short_length_variations uut (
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

        @(negedge clk); x = 0;
        @(negedge clk); x = 1;
        @(negedge clk); x = 0;
        @(negedge clk); x = 0;
        @(negedge clk); x = 1;
        @(negedge clk); x = 1;
        @(negedge clk); x = 0;
        @(negedge clk); x = 1;
        @(negedge clk); x = 1;
        @(negedge clk); x = 0;
        @(negedge clk); x = 0;

        #20;
        $finish;
    end

    always @(posedge clk) begin
        $display("x=%b | current_state=%b | y=%b",
                x, uut.current_state, y);
    end

endmodule
