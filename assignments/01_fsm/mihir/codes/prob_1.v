`timescale 1ns / 1ps

module question1(
    input clk,
    input rst,
    input x,
    output reg y
);

    parameter s0 = 2'b00;
    parameter s1 = 2'b01;
    parameter s2 = 2'b10;
    parameter s3 = 2'b11;

    reg [1:0] current_state, next_state;

    always @(posedge clk or posedge rst) begin
        if (rst)
            current_state <= s0;
        else
            current_state <= next_state;
    end

    always @(*) begin
        case(current_state)
            s0: begin
                if (x == 1'b0)
                    next_state = s0;
                else
                    next_state = s1;
            end

            s1: begin
                if (x == 1'b0)
                    next_state = s2;
                else
                    next_state = s3;
            end

            s2: begin
                if (x == 1'b0)
                    next_state = s0;
                else
                    next_state = s1;
            end

            s3: begin
                if (x == 1'b0)
                    next_state = s2;
                else
                    next_state = s3;
            end

            default: next_state = s0;
        endcase
    end

    always @(*) begin
        case(current_state)
            s0: y = 0;
            s1: y = 0;
            s2: y = x;
            s3: y = 1;
            default: y = 0;
        endcase
    end

endmodule