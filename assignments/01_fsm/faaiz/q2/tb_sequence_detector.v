
`timescale 1ns/1ps

module tb_sequence_detector;

    reg clk;
    reg rst;
    reg x;

    wire z_overlap;
    wire z_nonoverlap;

    seq_detector_overlap U1 (
        .clk(clk),
        .rst(rst),
        .x(x),
        .z(z_overlap)
    );

    seq_detector_nonoverlap U2 (
        .clk(clk),
        .rst(rst),
        .x(x),
        .z(z_nonoverlap)
    );


    always #5 clk = ~clk;

    reg [10:0] test_input;
    integer i;

    initial begin
        $dumpfile("sequence_detector.vcd");
        $dumpvars(0, tb_sequence_detector);
        
        clk = 0;
        rst = 1;
        x = 0;

        test_input = 11'b10101011010;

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
