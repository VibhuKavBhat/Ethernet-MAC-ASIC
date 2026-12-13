module Q4_moore(input clk, rst, x, output y);
    localparam [1:0] S0=0, S1=1, S2=2, S3=3;
    reg [1:0] cs, ns;

    always @(posedge clk or posedge rst)
        if (rst) cs <= S0;
        else     cs <= ns;

    always @(*)
        case (cs)
            S0: ns = x ? S1 : S0;
            S1: ns = x ? S2 : S0;
            S2: ns = x ? S2 : S3;
            S3: ns = x ? S2 : S0;
            default: ns = S0;
        endcase

    assign y = (cs == S2) || (cs == S3);  
endmodule