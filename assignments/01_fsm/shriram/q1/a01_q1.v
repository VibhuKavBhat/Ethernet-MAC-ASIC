// i asked AI if its better to write RTL for this as your regular FSM with next state decoder, output decoder etc,   or, write behaviorial code while practicing
// what i learnt is that, in actual applications, we should prefer to keep it as modular and behaviorial as possible.
// right now, im just implementing this to check the last 3 bits
// if the spec changes to last 16 bits or something later on, then ill have to redo everything, possibility of 2^15 case statements (worst case)
// so ive tried to write the RTL for this question in the manner i have.

// also, will try sv from next time... swalpa tight on deadline with other work :|


/*
1) Design a Finite State Machine (FSM) that will detect more than one number 1’s, in the previous three samples.
*/


// WITH PARAMETERS

module a01_q1 (
    input clk, x, rstn,
    output reg y
);

parameter n = 3;


reg [n-2:0] hist;
reg [n-2:0] count;
integer i;

always @(posedge clk or negedge rstn) begin
    if(!rstn) begin
        hist = 0;
        y = 0;
    end
    else begin
        hist <= {hist[n-3], x};    
        y <= count > 1'd1;
    end
end

always @(*) begin
    count = x;
    for(i = 0; i < n-1; i = i+ 1) begin
        count = count + hist[i];
    end
    // y = count > 1'd1;
end


endmodule






// // WITHOUT PARAMETERS

// module a01_q1 (
//     input clk, x, rstn,
//     output reg y
// );

// reg [1:0] hist;
// reg [1:0] count;
// integer i;

// always @(posedge clk or negedge rstn) begin
//     if(!rstn) begin
//         hist = 0;
//         y = 0;
//     end
//     else begin
//         hist <= {hist[0], x};    
//         y <= count > 1'd1;
//     end
// end

// always @(*) begin
//     count = x;
//     for(i = 0; i < 2; i = i+ 1) begin
//         count = count + hist[i];
//     end
//     // y = count > 1'd1;
// end


// endmodule


