`timescale 1ns/1ps

module tb_crc32;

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
    repeat(2) @(posedge clk); //==> Make sure to not use #10 if you are using a clock with a period of 10ns or less, as it may cause timing issues.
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
        errors=errors+1;
    end
    else begin
        $display("CRC check passed: Expected CRC=0x%h, Calculated CRC=0x%h", expected_crc, crc_out);
    end
end
endtask
    
integer i;
initial 
begin
    errors=0;  
    $display("Test 1 : Reset Test");
    reset();
    check_crc(32'h00000000); //After reset, CRC should be 0

    $display("Test 2: Passing A Single Zero Byte");
    init();
    send_data(8'h00); //Sending a single zero byte
    stop();
    check_crc(32'hD202EF8D); //Expected CRC for a single zero byte is 0xD202EF8D

    $display("Test 3: Passing A Single All One Byte");
    init();
    send_data(8'hFF); //Sending a single all one byte
    stop();
    check_crc(32'hFF000000); //Expected CRC for a single all one byte is 0xFF000000

    $display("Test 4: Passing A Standard Sequence of Bytes");
    init();
    for(i = 0; i < 9; i = i + 1)
        send_data(8'h31 + i);

    stop();
    check_crc(32'hCBF43926);


     if(errors == 0)
        $display("4 TESTS PASSED");
    else
        $display("FAILED: %0d errors", errors);

    $finish;

end


    initial 
    begin  // For GTK Wave
    $dumpfile("tb_crc32.vcd");
    $dumpvars(0, tb_crc32);
    end

endmodule
