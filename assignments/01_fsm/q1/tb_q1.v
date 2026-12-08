`timescale 1ns/1ps

module tb_q1;

    reg clk;
    reg rst;
    reg x;

    wire z;

    q1 dut(clk, rst, x, z);

    always #5 clk = ~clk;
    integer i;
    reg[9:0] seq = 10'b0101011001;
    initial begin
        $dumpfile("q1.vcd");
        $dumpvars(0, tb_q1);
        clk = 0; rst = 1; x = 0;
        #12;
        rst = 0;

        for(i = 9; i>= 0; i = i-1)begin
            x = seq[i];
            #12;
        end

        rst = 1;
        #7;

        $finish;
    end
endmodule