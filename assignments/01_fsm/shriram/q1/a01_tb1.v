`timescale 1ns/1ps

module tb();

reg clk, x, rstn;
wire y;

reg [9:0] ip = 10'b0101011001;
integer i;

a01_q1 uut(clk, x, rstn, y);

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

    for(i = 0; i<10; i = i+1) begin
        @(negedge clk) x = ip[9-i];
        
    end
    $finish;
end

endmodule