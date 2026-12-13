module Q2_over(input clk, rst, x, output reg y);
parameter [1:0] S0=0,S1=1,S2=2,S3=3;
reg [1:0] cs,ns;

always@(posedge clk, posedge rst)
begin
if(rst)
cs<=S0;
else
cs<=ns;
end

always@(*)
begin
case(cs)
S0: ns=(x==1?S1:S0);
S1: ns=(x==1?S1:S2);
S2: ns=(x==1?S3:S0);
S3: ns=(x==1?S1:S2);
default: ns=S0;
endcase
end

always@(*)
begin
case(cs)
S0: y=(x==1?0:0);
S1: y=(x==1?0:0);
S2: y=(x==1?0:0);
S3: y=(x==1?0:1);
default: y=0;
endcase
end

endmodule


module Q2_non_over(input clk, rst, x, output reg y);
parameter [1:0] S0=0,S1=1,S2=2,S3=3;
reg [1:0] cs,ns;

always@(posedge clk, posedge rst)
begin
if(rst)
cs<=S0;
else
cs<=ns;
end

always@(*)
begin
case(cs)
S0: ns=(x==1?S1:S0);
S1: ns=(x==1?S1:S2);
S2: ns=(x==1?S3:S0);
S3: ns=(x==1?S1:S0);   
default: ns=S0;
endcase
end

always@(*)
begin
case(cs)
S0: y=(x==1?0:0);
S1: y=(x==1?0:0);
S2: y=(x==1?0:0);
S3: y=(x==1?0:1);
default: y=0;
endcase
end

endmodule