module q1(
    input wire clk,
    input wire rst,
    input wire x,

    output reg z
);

    parameter   A = 2'b00,
                B = 2'b01,
                C = 2'b10,
                D = 2'b11;

    reg[1:0] state, next_state;

    always@(posedge clk)begin
        if(rst)begin
            state <= A;
        end else begin
            state <= next_state;
        end
    end

    always @(*) begin
        next_state = A;
        z = 0;

        case (state)
            A: begin
                if(x) begin
                    next_state = B;
                end else begin
                    next_state = A;
                end
            end 

            B : begin
                if(x) begin
                    next_state = D;
                    z = 1;
                end else begin
                    next_state = C;
                end
            end

            C: begin
                if(x) begin
                    next_state = B;
                    z=1;
                end else begin
                    next_state = A;
                end
            end

            D: begin
                z = 1;
                if(x) begin
                    next_state = D;
                end else begin
                    next_state = C;
                end
            end
            default: begin
                next_state = A;
                z = 0;
            end
        endcase
    end
endmodule