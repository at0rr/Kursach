`timescale 1ns/1ps

module soc_top #(
    parameter ROM_FILE = "",
    parameter RAM_FILE = "",
    parameter ROM_BINARY = 0
) (
    input wire clk, reset,
    input wire [3:0] key_data_i,
    input wire key_strobe_i,
    output wire key_ready_o,
    input wire [15:0] seed_i,
    output wire led_o, score_mode_o,
    output wire [6:0] seg0_o, seg1_o, seg2_o, seg3_o,
    output wire halted, fault
);
    wire rom_request, data_rd, data_wr;
    wire [9:0] pc;
    wire [31:0] rom_data;
    wire [15:0] data_addr, data_wdata, ram_rdata, mmio_rdata;
    wire ram_select = data_addr[15:8] == 8'h00;
    wire mmio_select = data_addr[15:8] == 8'hf0;
    // The target accepts a request at the next rising edge. Save the selected
    // device alongside its registered read result for WRITEBACK.
    reg [1:0] read_source;
    wire [15:0] data_rdata = read_source[0] ? ram_rdata :
                             read_source[1] ? mmio_rdata : 16'd0;

    always @(posedge clk) begin
        if (reset) read_source <= 2'b00;
        else if (data_rd) read_source <= {mmio_select, ram_select};
    end

    cpu_core core (
        .clk(clk), .reset(reset), .rom_request(rom_request), .pc(pc), .rom_data(rom_data),
        .data_addr(data_addr), .data_wdata(data_wdata), .data_rd(data_rd),
        .data_wr(data_wr), .data_ready(1'b1), .data_rdata(data_rdata),
        .halted(halted), .fault(fault)
    );
    memory_top #(.ROM_FILE(ROM_FILE), .RAM_FILE(RAM_FILE), .ROM_BINARY(ROM_BINARY)) memory (
        .clk(clk), .rom_request(rom_request), .pc(pc), .rom_data(rom_data),
        .ram_rd(data_rd && ram_select), .ram_wr(data_wr && ram_select),
        .ram_addr(data_addr[7:0]), .ram_wdata(data_wdata), .ram_rdata(ram_rdata)
    );
    mmio peripherals (
        .clk(clk), .reset(reset), .rd(data_rd && mmio_select), .wr(data_wr && mmio_select),
        .addr(data_addr), .wdata(data_wdata), .rdata(mmio_rdata),
        .key_data_i(key_data_i), .key_strobe_i(key_strobe_i), .key_ready_o(key_ready_o),
        .seed_i(seed_i), .led_o(led_o), .score_mode_o(score_mode_o), .seg0_o(seg0_o), .seg1_o(seg1_o),
        .seg2_o(seg2_o), .seg3_o(seg3_o)
    );
endmodule
