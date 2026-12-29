`timescale 1ps/

module crc32_tb;

//First initialising all input/outputs
reg clk;
reg rst_n;
reg crc_init;
reg crc_en;
reg [7:0] crc_din;

wire [31:0] crc_out;

integer errors; //For counting number of errors

//Making clock =125MHz

initial 
begin
    clk=0;
    //f=125MHz, T=8ns
end
always #4 clk=~clk;

crc32 DUT(
    .clk(clk),
    .rst_n(rst_n),
    .crc_init(crc_init),
    .crc_en(crc_en),
    .crc_din(crc_din),
    .crc_out(crc_out)
);



task reset; //task to reset the DUT
begin 
    rst_n=0;
    crc_init=0;
    crc_en=0;
    crc_din=0;
    #10; //or use repeat(2) @(posedge clk); ==> Make sure to not use #10 if you are using a clock with a period of 10ns or less, as it may cause timing issues.
    rst_n=1;
end
endtask



task init;  //Used before starting the CRC calculation to initialise the CRC register to its initial value
begin
@(negedge clk);
    crc_init=1;
    crc_en=0;
    @(negedge clk);
    crc_init=0;
end
endtask
//Could use reset instead of init, but init is more specific to the CRC calculation process
//But seeing the bigger picture , separate reset and init tasks are better for modularity and clarity in the testbench.

task send_data(input [7:0] data); //task to send data byte by byte to the DUT for CRC calculation

begin
    @(negedge clk);
    crc_din=data;
    crc_en=1;
end
endtask

task stop; //Just for stopping the CRC calculation after all data has been sent, to avoid any further changes to the CRC register
begin
    @(negedge clk);
crc_en=0;
end
endtask
    
integer err=0; //For counting number of errors
task check_crc(input [31:0] expected_crc); //task to check the calculated CRC against the expected CRC value
begin
    @(negedge clk);
    if(crc_out!==expected_crc) begin
        $display("Error: Expected CRC=0x%h, Calculated CRC=0x%h", expected_crc, crc_out);
        err=err+1;
    end
    else begin
        $display("CRC check passed: Expected CRC=0x%h, Calculated CRC=0x%h", expected_crc, crc_out);
    end
end
endtask
    
    initial 
    begin  // For GTK Wave
    $dumpfile("crc32_tb.vcd");
    $dumpvars(0, crc32_tb);
    end

endmodule
