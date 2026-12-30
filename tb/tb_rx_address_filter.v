`timescale 1ns / 1ps
`default_nettype none

module tb_rx_address_filter;

    reg  [47:0] dest_mac     = 48'd0;
    reg  [47:0] cfg_mac_addr = 48'h02_11_22_33_44_55;
    wire        addr_match;
    integer     errors = 0;
    integer     i;

    rx_address_filter dut (
        .dest_mac     (dest_mac),
        .cfg_mac_addr (cfg_mac_addr),
        .addr_match   (addr_match)
    );

    task check;
        input [47:0] dest;
        input        expected;
        begin
            dest_mac = dest;
            #1;
            if (addr_match !== expected) begin
                errors = errors + 1;
                $display("FAIL: dest=%h cfg=%h match=%b expected=%b",
                         dest, cfg_mac_addr, addr_match, expected);
            end
        end
    endtask

    initial begin
        check(48'h02_11_22_33_44_55, 1'b1);    
        check(48'hFF_FF_FF_FF_FF_FF, 1'b0);    
        check(48'h55_44_33_22_11_02, 1'b0);    // byte-reversed
        check(48'h00_00_00_00_00_00, 1'b0);
        check(48'h01_00_5E_00_00_01, 1'b0);    

        // Every single-bit difference must be rejected
        for (i = 0; i < 48; i = i + 1) begin
            check(cfg_mac_addr ^ (48'd1 << i), 1'b0);  
        end

        // Address change takes effect immediately
        cfg_mac_addr = 48'hAA_BB_CC_DD_EE_01;
        check(48'hAA_BB_CC_DD_EE_01, 1'b1);
        check(48'h02_11_22_33_44_55, 1'b0);

        if (errors == 0) $display("tb_rx_address_filter: PASS");
        else             $display("tb_rx_address_filter: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule

`default_nettype wire