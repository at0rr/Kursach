`timescale 1ns/1ps

module memory_top #(
    parameter ROM_FILE = "",
    parameter RAM_FILE = "",
    parameter ROM_BINARY = 0
) (
    input wire clk, rom_request,
    input wire [9:0] pc,
    output reg [31:0] rom_data,
    input wire ram_rd, ram_wr,
    input wire [7:0] ram_addr,
    input wire [15:0] ram_wdata,
    output reg [15:0] ram_rdata
);
    reg [31:0] rom [0:1023];
    reg [15:0] ram [0:255];
    integer i;

    initial begin
        for (i = 0; i < 1024; i = i + 1) rom[i] = 32'd0;
        for (i = 0; i < 256; i = i + 1) ram[i] = 16'd0;
        if (ROM_FILE != "") begin
            if (ROM_BINARY) $readmemb(ROM_FILE, rom);
            else $readmemh(ROM_FILE, rom);
        end
        if (RAM_FILE != "") $readmemb(RAM_FILE, ram);
    end

    always @(posedge clk) begin
        if (rom_request) rom_data <= rom[pc];
        if (ram_wr) ram[ram_addr] <= ram_wdata;
        if (ram_rd) ram_rdata <= ram[ram_addr];
    end
endmodule
