`timescale 1ns / 1ps

module divisibility_test(
    input clk,rst,x,
    output reg y
    );
    
    parameter s0 = 3'b000;
    parameter s1 = 3'b001;
    parameter s2 = 3'b010;
    parameter s3 = 3'b011;
    parameter s4 = 3'b100;
    
    reg [2:0] current_state,next_state;
    
    always @(posedge clk or posedge rst) begin
        if(rst)
            current_state <= s0;
        else
            current_state <= next_state;
    end
    
    always @(*) begin
        case(current_state)
            s0:
                if(x==1'b0) 
                    next_state = s0;
                else
                    next_state = s1;
            
            s1:
                if(x==1'b0)
                    next_state = s2;
                else
                    next_state = s3;
            
            s2:
                if(x==1'b0)
                    next_state = s4;
                else
                    next_state = s0;
            
            s3:
                if(x==1'b0)
                    next_state = s1;
                else
                    next_state = s2;
            
            s4:
                if(x==1'b0)
                    next_state = s3;
                else
                    next_state = s4;
            
            default: next_state = s0;
            
        endcase
    end
    
    always @(*) begin
        case(current_state)
            s0: y = 1;
            s1: y = 0;
            s2: y = 0;
            s3: y = 0;
            s4: y = 0;
            
            default: y = 0;
        endcase
    end
                
endmodule
