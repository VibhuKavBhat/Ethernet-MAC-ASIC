
module glitch_filter (
    input wire clk,
    input wire rst,
    input wire x,
    output reg z
);

    parameter S0 = 2'b00,
              S1 = 2'b01,
              S2 = 2'b10,
              S3 = 2'b11;

    reg [1:0] state, next_state;


    always @(posedge clk or posedge rst) begin
        if (rst)
            state <= S0;
        else
            state <= next_state;
    end


    /* I've chosen  a moore machine here, because the output should show the accepted
       inputs, and should not change with instantaneous changes to the input.
    */
    always @(*) begin
        next_state = state;
        z = 1'b0;

        case (state)

            S0: begin
                if (x)
                    next_state = S1;
                else
                    next_state = S0;
                z = 1'b0;
            end

            S1: begin
                if (x)
                    next_state = S2;
                else
                    next_state = S0;
                z = 1'b0;
            end

            S2: begin
                if (x)
                    next_state = S2;
                else
                    next_state = S3;
                z = 1'b1;
            end

            S3: begin
                if (x)
                    next_state = S2;
                else
                    next_state = S0;
                z = 1'b1;
            end

            default: begin
                next_state = S0;
                z = 1'b0;
            end

        endcase
    end

endmodule
