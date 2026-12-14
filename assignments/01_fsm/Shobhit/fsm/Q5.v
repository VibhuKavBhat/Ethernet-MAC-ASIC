module Q5(input clk, rst, x, output reg y);
parameter [2:0] S0=0, S1=1, S2=2, S3=3, S4=4;
reg [2:0] cs, ns;     

always @(posedge clk or posedge rst)
    if (rst) cs <= S0;
    else     cs <= ns;

always @(*)
    case (cs)
        S0: ns = x ? S1 : S0;
        S1: ns = x ? S3 : S2;
        S2: ns = x ? S0 : S4;
        S3: ns = x ? S2 : S1;
        S4: ns = x ? S4 : S3;
        default: ns = S0;
    endcase

always @(*)
    y = (cs == S0 && !x) || (cs == S2 && x);   
endmodule