`timescale 1ns/1ps

module Q2_tb;

reg clk = 0;
reg rst, x;
wire y_over, y_non;

Q2_over     dut_over (.clk(clk), .rst(rst), .x(x), .y(y_over));
Q2_non_over dut_non  (.clk(clk), .rst(rst), .x(x), .y(y_non));

always #5 clk = ~clk;

initial begin
    rst = 1; x = 0;
    #12 rst = 0;
    #10 x = 1;
    #10 x = 0;
    #10 x = 1;
    #10 x = 0;
    #10 x = 1;
    #10 x = 0;
    #10 x = 1;
    #10 x = 1;
    #10 x = 0;
    #10 x = 1;
    #10 x = 0;
    #20 $stop;
end

endmodule