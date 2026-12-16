`timescale 1ns/1ps
`include "isa.vh"

module control_unit (
    input wire clk, reset,
    input wire [7:0] op,
    input wire ready, equal, less_unsigned,
    output wire fetch_request, fetch_latch, execute, writeback,
    output wire read_data, write_data, jump, halted,
    output reg fault
);
    localparam FETCH_REQUEST = 3'd0, FETCH_LATCH = 3'd1, EXECUTE = 3'd2,
               WRITEBACK = 3'd3, STOPPED = 3'd4;
    reg [2:0] state;

    assign fetch_request = !reset && state == FETCH_REQUEST;
    assign fetch_latch = !reset && state == FETCH_LATCH;
    assign execute = !reset && state == EXECUTE;
    assign writeback = !reset && state == WRITEBACK;
    assign halted = state == STOPPED;
    assign read_data = execute && op == `OP_LOAD;
    assign write_data = execute && op == `OP_STORE;
    assign jump = execute && (op == `OP_JUMP ||
                             (op == `OP_BEQ && equal) ||
                             (op == `OP_BNE && !equal) ||
                             (op == `OP_BLTU && less_unsigned));

    always @(posedge clk) begin
        if (reset) begin
            state <= FETCH_REQUEST;
            fault <= 1'b0;
        end else begin
            case (state)
                FETCH_REQUEST: state <= FETCH_LATCH;
                FETCH_LATCH: state <= EXECUTE;
                EXECUTE: begin
                    case (op)
                        `OP_HALT: state <= STOPPED;
                        `OP_LDI, `OP_ADD, `OP_SUB, `OP_AND, `OP_OR, `OP_XOR,
                        `OP_NOT, `OP_ADDI, `OP_SHL, `OP_SHR, `OP_BULL_COW:
                            state <= WRITEBACK;
                        `OP_LOAD:  if (ready) state <= WRITEBACK;
                        `OP_STORE: if (ready) state <= FETCH_REQUEST;
                        `OP_JUMP, `OP_BEQ, `OP_BNE, `OP_BLTU: state <= FETCH_REQUEST;
                        default: begin
                            fault <= 1'b1;
                            state <= STOPPED;
                        end
                    endcase
                end
                WRITEBACK: state <= FETCH_REQUEST;
                STOPPED: state <= STOPPED;
                default: begin
                    fault <= 1'b1;
                    state <= STOPPED;
                end
            endcase
        end
    end
endmodule
