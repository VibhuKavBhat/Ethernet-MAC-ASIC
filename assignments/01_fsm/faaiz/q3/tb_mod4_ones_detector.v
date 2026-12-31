
`timescale 1ns/1ps

module tb_mod4_ones_detector;

    reg clk;
    reg rst;
    reg x;

    wire z;

    reg [10:0] test_input;
    integer i;

    mod4_ones_detector uut (
        .clk(clk),
        .rst(rst),
        .x(x),
        .z(z)
    );

    always #5 clk = ~clk;

    initial begin

        // GTKWave dump
        $dumpfile("mod4_ones.vcd");
        $dumpvars(0, tb_mod4_ones_detector);

        clk = 0;
        rst = 1;
        x = 0;

        test_input = 11'b11111101001;

        #12;
        rst = 0;


        //simulating the glitches.
        //the output changes immediately, even if posedge of clk has not occured
        #1;
        x = 1;
        #1;
        x = 0;

        
        for (i = 10; i >= 0; i = i - 1) begin
            @(negedge clk);
            x = test_input[i];
        end

        @(negedge clk);
        $finish;

    end

endmodule
