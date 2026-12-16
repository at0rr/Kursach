`timescale 1ns/1ps
`include "isa.vh"

module alu (
    input wire [7:0] op,
    input wire [15:0] a, b, imm,
    output reg [15:0] result,
    output wire equal, less_unsigned
);
    assign equal = (a == b);
    assign less_unsigned = (a < b);

    always @* begin
        case (op)
            `OP_LDI:  result = imm;
            `OP_ADD:  result = a + b;
            `OP_SUB:  result = a - b;
            `OP_AND:  result = a & b;
            `OP_OR:   result = a | b;
            `OP_XOR:  result = a ^ b;
            `OP_NOT:  result = ~a;
            `OP_ADDI: result = a + imm;
            `OP_SHL:  result = a << imm[3:0];
            `OP_SHR:  result = a >> imm[3:0];
            default:  result = 16'd0;
        endcase
    end
endmodule
