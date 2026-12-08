
`timescale 1ns/1ps

module tb_glitch_filter;

    reg clk;
    reg rst;
    reg x;

    wire z;

    reg [10:0] test_input;
    integer i;

    glitch_filter uut (
        .clk(clk),
        .rst(rst),
        .x(x),
        .z(z)
    );

    always #5 clk = ~clk;

    initial begin

        $dumpfile("glitch_filter.vcd");
        $dumpvars(0, tb_glitch_filter);

        clk = 0;
        rst = 1;
        x = 0;

        test_input = 11'b01001101100;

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
