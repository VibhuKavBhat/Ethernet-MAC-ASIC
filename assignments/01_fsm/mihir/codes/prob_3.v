`timescale 1ns / 1ps

module prob_3(
    input clk,rst,x,
    output reg y
    );
    
    parameter s0 = 2'b00;
    parameter s1 = 2'b01;
    parameter s2 = 2'b10;
    parameter s3 = 2'b11;
    
    reg [1:0] current_state,next_state;
    
    always @(posedge clk or posedge rst) begin
        if(rst) begin
            current_state <= s0;
            y <= 0;
        end
        else 
            current_state <= next_state;
    end
    
    always @(*) begin
        case(current_state)
            
            s0:
                if(x==1'b0) begin
                    next_state = s0;
                    y = 1;
                end
                
                else begin
                    next_state = s1;
                    y = 0;
                end
               
            s1:
                if(x==1'b0) begin
                    next_state = s1;
                    y = 0;
                end
                
                else begin
                    next_state = s2;
                    y = 0;
                end
                
            s2:
                if(x==1'b0) begin
                    next_state = s2;
                    y = 0;
                end
                
                else begin
                    next_state = s3;
                    y = 0;
                end
                
            s3:
                if(x==1'b0) begin
                    next_state = s3;
                    y = 0;
                end
                
                else begin
                    next_state = s0;
                    y = 1;
                end
                
            default begin
                next_state = s0;
                y = 0;
            end
        endcase
    end

endmodule
