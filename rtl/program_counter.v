`timescale 1ns/1ps

module program_counter (
    input wire clk, reset, advance, jump,
    input wire [9:0] target,
    output reg [9:0] pc
);
    always @(posedge clk) begin
        if (reset)
            pc <= 10'd0;
        else if (jump)
            pc <= target;
        else if (advance)
            pc <= pc + 10'd1;
    end
endmodule
