// 5) Design an FSM for a serial binary input which is divisible by 5. 


module a01_q5 (
    input clk, x, rstn,
    output reg y
);

reg [2:0] rem;

always @(posedge clk or negedge rstn) begin
    if(!rstn) begin
        rem <= 0;
        y <= 0;
    end

    else begin
    
        rem <= ((rem << 1) + x) % 5;        //to acc next digit, prev digits left shifted by 1. new digit is added to prev bits. new modulus is counted

        y <= (((rem << 1) + x) % 5) == 0; // gotta calc this again, otherwise it will be updated in the next clk cycle
    end

end
    
endmodule