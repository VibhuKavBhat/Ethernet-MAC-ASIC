module divisible_by_5 (
    input wire clk,
    input wire rst,
    input wire x,
    output reg z
);

    parameter S0 = 3'b000,
              S1 = 3'b001,
              S2 = 3'b010,
              S3 = 3'b011,
              S4 = 3'b100;

    reg [2:0] state, next_state;

    always @(posedge clk or posedge rst) begin
        if (rst)
            state <= S0;
        else
            state <= next_state;
    end


    always @(*) begin

        next_state = state;
        z = 1'b0;

        case (state)

            S0: begin
                if (x)
                    next_state = S1;
                else
                    next_state = S0;
            end

            S1: begin
                if (x)
                    next_state = S3;
                else
                    next_state = S2;
            end

            S2: begin
                if (x)
                    next_state = S0;
                else
                    next_state = S4;
            end

            S3: begin
                if (x)
                    next_state = S2;
                else
                    next_state = S1;
            end

            S4: begin
                if (x)
                    next_state = S4;
                else
                    next_state = S3;
            end

            default: begin
                next_state = S0;
            end

        endcase

        // output is 1 when the new remainder is zero
        if (next_state == S0)
            z = 1'b1;

    end

endmodule
