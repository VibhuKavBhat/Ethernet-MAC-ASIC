`timescale 1ns/1ps

module axi_stream #(parameter data_width=32, parameter keep_width=data_width/8) 
(input wire axi_clk,
input wire rst_n,

//tx
input wire [data_width-1:0]s_axis_tx_tdata,
input wire [keep_width-1:0]s_axis_tx_tkeep,
input wire s_axis_tx_tvalid,
output wire s_axis_tx_tready,
input wire s_axis_tx_tlast,

//from axi stream perspective
input wire wr_full,
output wire wr_en,
output wire [data_width-1:0]wr_data,
output wire [keep_width-1:0]wr_user,
output wire wr_last,

//rx
output wire [data_width-1:0]m_axis_rx_tdata,
output wire [keep_width-1:0]m_axis_rx_tkeep,
output wire m_axis_rx_tvalid,
input wire m_axis_rx_tready,
output wire m_axis_rx_tlast,

//from axi stream perspective
input wire [data_width-1:0] rd_data,
input wire [keep_width-1:0] rd_user, //rd_user is the same as tkeep
input wire rd_last,
input wire rd_valid,   // High for 1 cycle when rd_data is valid
input wire rd_empty,
output wire rd_en // Pop word when !rd_empty (1-cycle read latency)
);


//TX write side
//check once
wire tx_handshake;
assign s_axis_tx_tready = !wr_full; //combinational ready
assign tx_handshake = s_axis_tx_tvalid && s_axis_tx_tready;
assign wr_en = tx_handshake;
assign wr_data = s_axis_tx_tdata;
assign wr_user = s_axis_tx_tkeep;
assign wr_last = s_axis_tx_tlast;

//RX read side
reg [data_width-1:0] front_data,  skid_data;
reg [keep_width-1:0] front_keep,  skid_keep;
reg front_valid, skid_valid;
reg front_last,  skid_last;
reg inflight; //1 if a packet is in flight, 0 otherwise
wire [1:0]total; //sum of packets in skid buffer+incoming packets
wire rx_handshake;
wire front_empty;

//aligning stream to front side of skid buffer
assign m_axis_rx_tdata = front_data;
assign m_axis_rx_tkeep = front_keep;
assign m_axis_rx_tlast = front_last;
assign m_axis_rx_tvalid = front_valid;

assign rx_handshake = front_valid && m_axis_rx_tready;
assign front_empty = (!front_valid) || rx_handshake;

//compute rd_en condition
assign total= {1'b0, front_valid} + {1'b0, skid_valid} + {1'b0, inflight} - {1'b0, rx_handshake}; //to evaluate RHS in two bits
assign rd_en= (total<2)&&(!rd_empty);

//in posedge clk, track midflight packet/update both buffer slots

always @(posedge axi_clk or negedge rst_n) begin
    if(!rst_n) begin
        front_data<=0;
        front_keep<=0;
        front_valid<=0;
        front_last<=0;
        skid_data<=0;
        skid_keep<=0;
        skid_valid<=0;
        skid_last<=0;
        inflight<=0;
    end else begin
        inflight<=rd_en;
        if(front_empty) begin
            if(skid_valid) begin
                //promote skid data to front
                //if rd_valid then promote rd_data to skid data, skid_valid=1
                //else skid_valid=0
                //front_valid remains 1
                front_valid <= 1;

                front_data <= skid_data;
                front_keep <= skid_keep;
                front_last <= skid_last;

                if(rd_valid) begin
                    skid_data <= rd_data;
                    skid_keep <= rd_user;
                    skid_last <= rd_last;
                    skid_valid <= 1;
                end else begin
                    skid_valid <= 0;
                end

            end else begin
                //if rd_valid then promote rd_data to front, front_valid=1
                //else front_valid=0
                //skid_valid remains 0
                if(rd_valid) begin
                    front_data <= rd_data;
                    front_keep <= rd_user;
                    front_last <= rd_last;
                    front_valid <= 1;

                    skid_valid <= 0;
                end else begin
                    front_valid <= 0;
                end
            end
        end else begin
            //if rd_valid then promote rd_data to skid data, skid_valid=1
            //else skid_valid remains 0
            if(rd_valid) begin
                if(!skid_valid) begin
                    skid_data <= rd_data;
                    skid_keep <= rd_user;
                    skid_last <= rd_last;
                    skid_valid <= 1;
                end else begin
                    skid_valid <= 1;
                end
            end
        end
    end
end

endmodule