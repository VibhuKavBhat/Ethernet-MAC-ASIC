// Some things worth knowing I noted down here(Worth Knowing):
// Pulse crc_init one rising edge before accepting the first protected byte.
// If crc_init and crc_en are both high, load the seed and skip the byte.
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

localparam [31:0] CRC_POLY = 32'hEDB88320; // Reflected Ethernet CRC-32 mask

wire [31:0] bit_state [0:8];

genvar i;

assign bit_state[0] = crc_reg;//First state is the current CRC value, which will be shifted and XORed with the polynomial based on the input data   

generate
    for (i = 0; i < 8; i = i + 1) begin : gen_crc_bit
        wire feedback;

        assign feedback = bit_state[i][0] ^ crc_din[i];
        assign bit_state[i + 1] = (bit_state[i] >> 1) ^
                                  (feedback ? CRC_POLY : 32'h00000000);
    end
endgenerate

assign crc_next = bit_state[8];//The next CRC value is the result after processing all 8 bits of the input data byte.


assign crc_out = ~crc_reg; // Apply the final complement to the saved state

endmodule