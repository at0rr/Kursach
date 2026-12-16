`timescale 1ns/1ps

module register_file (
    input wire clk, reset,
    input wire [3:0] read_a, read_b, write_addr,
    input wire write_en,
    input wire [15:0] write_data,
    output wire [15:0] a, b
);
    reg [15:0] registers [1:15];
    integer i;

    assign a = read_a == 4'd0 ? 16'd0 : registers[read_a];
    assign b = read_b == 4'd0 ? 16'd0 : registers[read_b];

    always @(posedge clk) begin
        if (reset) begin
            for (i = 1; i < 16; i = i + 1)
                registers[i] <= 16'd0;
        end else if (write_en && write_addr != 4'd0) begin
            registers[write_addr] <= write_data;
        end
    end
endmodule
