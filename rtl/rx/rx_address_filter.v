`timescale 1ns / 1ps
`default_nettype none

module rx_address_filter (
    input  wire [47:0] dest_mac,      // destination address of the frame
    input  wire [47:0] cfg_mac_addr,  // this mac's address
    output wire        addr_match     // 1 = accept
);

    assign addr_match = (dest_mac == cfg_mac_addr);
    
endmodule

`default_nettype wire