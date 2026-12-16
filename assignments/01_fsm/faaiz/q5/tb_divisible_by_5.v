
`timescale 1ns/1ps

module tb_divisible_by_5;

    reg clk, rst, x;
    wire z;

    reg [10:0] test_input;
    //reg [5:0] test1;
    //reg [3:0] test2;
    //reg [2:0] test3;
    integer i;

    divisible_by_5 uut (
        .clk(clk),
        .rst(rst),
        .x(x),
        .z(z)
    );

    always #5 clk = ~clk;

    initial begin
        $dumpfile("divisible_by_5.vcd");
        $dumpvars(0, tb_divisible_by_5);

        clk = 0;
        rst = 1;
        x = 0;

        test_input = 11'b00000000101;
        //test_input = 11'b10110100101;
        //expected output for test_input: 00100111001
        //test1 = 6'b110001
        //test2 = 4'b1111
        //test3 = 3'b101

        #12;
        rst = 0;

        for (i = 10; i >= 0; i = i - 1) begin
            @(negedge clk);
            x = test_input[i];
        end

        @(negedge clk);
        $finish;
    end

endmodule
