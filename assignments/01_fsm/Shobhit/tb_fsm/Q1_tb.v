`timescale 1ns/1ps
module Q1_tb;
reg clk, rst, x;
wire y;

Q1 DUT(clk,rst,x,y);


initial clk=0;
always #5 clk=~clk;

initial
begin

rst=0;
x=0;

#10; rst=1;


#10;x=1;
#10;x=0;
#10;x=1;
#10;x=0;
#10;x=0;
#10;x=1;
#10;x=1;
end
endmodule