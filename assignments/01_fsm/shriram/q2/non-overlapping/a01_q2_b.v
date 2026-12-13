// 2) Design an FSM for a serial sequence detector for the pattern “1010” with 
// a) overlapping



module a01_q2_b (
    input clk,  x,rstn,
    output reg y
);
    
reg [2:0] hist;

always @(posedge clk or negedge rstn) begin
    if(!rstn) begin
        hist <= 0;
        y <= 0;
    end


    else begin
        y <= (x == 0) && (hist ==  3'b101);
        
        if(y == 1'b1) hist <= 0;
        else hist <= {hist[1:0], x};
        
    end
end

endmodule