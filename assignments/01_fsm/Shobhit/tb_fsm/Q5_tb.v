`timescale 1ns/1ps

module Q5_tb;

reg clk = 0;
reg rst, x;
wire y;

Q5 dut (.clk(clk), .rst(rst), .x(x), .y(y));

always #5 clk = ~clk;

initial begin
    rst = 1; x = 0;
    #12 rst = 0;
    #10 x = 1;
    #10 x = 0;
    #10 x = 1;
    #10 x = 1;
    #10 x = 0;
    #10 x = 1;
    #10 x = 0;
    #10 x = 0;
    #10 x = 1;
    #10 x = 0;
    #10 x = 1;
    #20 $stop;
end

endmodule