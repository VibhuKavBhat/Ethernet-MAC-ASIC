`timescale 1ns / 1ps

module tb_divisibility_test;

    reg clk, rst, x;
    wire y;

    divisibility_test uut (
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
        @(negedge clk); x = 0;
        @(negedge clk); x = 1;
        @(negedge clk); x = 1;
        @(negedge clk); x = 0;
        @(negedge clk); x = 1;
        @(negedge clk); x = 0;
        @(negedge clk); x = 0;
        @(negedge clk); x = 1;
        @(negedge clk); x = 0;
        @(negedge clk); x = 1;

        @(negedge clk);
        #20;
        $finish;
    end

    initial begin
    $display("Time | x | current_state | y");
    forever begin
        @(posedge clk);
        #1;
        if (!rst)
            $display("%0t | %b | %b | %b",
                     $time, x, uut.current_state, y);
    end
end

endmodule