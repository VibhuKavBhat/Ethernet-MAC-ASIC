// Some things worth knowing I noted down here(Worth Knowing):
// crc_en has high priority than crc_init. If both are high, crc_en will be used and crc_init will be ignored.
// Pulse crc_init one edge before accepting the first protected byte.
// If crc_init and crc_en overlap, initialization wins and the byte is skipped.










module crc32 (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        crc_init,
    input  wire        crc_en,
    input  wire [7:0]  crc_din,
    output wire [31:0] crc_out
);



localparam [31:0] CRC_INIT=32'hFFFFFFFF; /*Fixed initial value for CRC32 
calculation(each frame should start with this value, can be initialized during
the inter packet gap)*/

reg [31:0] crc_reg; // Holds the CRC value while din is being processed


wire [31:0] crc_next;//Combinational result of the next CRC value based on the current CRC value and the input data

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        crc_reg <= CRC_INIT;
    else if (crc_init)
        crc_reg <= CRC_INIT;
    else if (crc_en)
        crc_reg <= crc_next;
end



endmodule