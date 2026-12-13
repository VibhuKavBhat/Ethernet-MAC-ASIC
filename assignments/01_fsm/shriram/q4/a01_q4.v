// 4) Design an FSM that eliminates short length variations, ie. those changes which have a duration lesser than 2 clock cycles.

module a01_q4 (
    input clk, x, rstn,
    output reg y
);

reg s0, s1;

always @(posedge clk or negedge rstn) begin
    if(!rstn) begin
        s0 = 0; s1 = 0;
        y <=0;
    end
    else begin
        s1 <= s0;
        s0 <= x;

        if(x == s0) begin
            y <= x;
        end
        else y <= s1;

    end
end


endmodule