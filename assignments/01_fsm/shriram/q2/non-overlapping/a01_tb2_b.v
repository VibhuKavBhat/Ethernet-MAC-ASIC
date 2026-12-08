`timescale 1ns/1ps

module tb();

reg clk, x, rstn;
wire y;

reg [10:0] ip = 11'b10101011010;
integer i;

a01_q2_b uut(clk, x, rstn, y);

initial begin
   clk = 0;
   forever clk = #5 ~clk; 
end

initial begin
    $dumpfile("wvf.vcd");
    $dumpvars(0, tb);

    rstn = 0; x = 0;
    #10;
    rstn = 1;

    for(i = 0; i<11; i = i+1) begin
        @(negedge clk) x = ip[10-i];
        
    end
    #20;
    $finish;
end

endmodule