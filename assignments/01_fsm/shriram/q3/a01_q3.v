// 3) Design an FSM to check if the number of 1’s in the given inputs together is multiple of 4 or not. 

module a01_q3 (
    input clk, x, rstn,
    output reg y
);

reg [1:0] count;

always @(posedge clk or negedge rstn) begin
    if(!rstn) begin
        count <= 0;
        y <= 0;
    end

    else begin
        
        y <= 0;

        if(x) begin
            count <= count + 1'b1; // overflows afteer 4 automatically
            if(count == 2'd3) y <= 1'b1;

        end
    end
end
endmodule