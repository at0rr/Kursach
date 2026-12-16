`timescale 1ns/1ps
`include "isa.vh"

module cpu_core (
    input wire clk, reset,
    output wire rom_request,
    output wire [9:0] pc,
    input wire [31:0] rom_data,
    output wire [15:0] data_addr, data_wdata,
    output wire data_rd, data_wr,
    input wire data_ready,
    input wire [15:0] data_rdata,
    output wire halted, fault
);
    reg [31:0] ir;
    reg [15:0] exec_result;
    wire [7:0] op = ir[31:24];
    wire [3:0] rd = ir[23:20];
    wire [3:0] ra = ir[19:16];
    wire [3:0] rb = ir[15:12];
    wire [15:0] imm = ir[15:0];
    wire use_rd = op == `OP_STORE || op == `OP_BEQ || op == `OP_BNE || op == `OP_BLTU;
    wire [3:0] operand_a = use_rd && op != `OP_STORE ? rd : ra;
    wire [3:0] operand_b = op == `OP_STORE ? rd : use_rd ? ra : rb;
    wire [15:0] a, b, alu_result, score;
    wire score_valid, equal, less_unsigned, fetch_latch, execute, writeback, jump;
    wire [15:0] wb_data = op == `OP_LOAD ? data_rdata : exec_result;

    assign data_addr = a + imm;
    assign data_wdata = b;

    program_counter counter (
        .clk(clk), .reset(reset), .advance(fetch_latch), .jump(jump),
        .target(imm[9:0]), .pc(pc)
    );
    register_file registers (
        .clk(clk), .reset(reset), .read_a(operand_a), .read_b(operand_b),
        .write_addr(rd), .write_en(writeback), .write_data(wb_data), .a(a), .b(b)
    );
    alu arithmetic (
        .op(op), .a(a), .b(b), .imm(imm), .result(alu_result),
        .equal(equal), .less_unsigned(less_unsigned)
    );
    bull_cow_calc accelerator (
        .secret_i(a), .guess_i(b), .result_o(score), .valid_o(score_valid)
    );
    control_unit control (
        .clk(clk), .reset(reset), .op(op), .ready(data_ready),
        .equal(equal), .less_unsigned(less_unsigned), .fetch_request(rom_request),
        .fetch_latch(fetch_latch), .execute(execute), .writeback(writeback),
        .read_data(data_rd), .write_data(data_wr), .jump(jump), .halted(halted),
        .fault(fault)
    );

    always @(posedge clk) begin
        if (reset) begin
            ir <= 32'd0;
            exec_result <= 16'd0;
        end else begin
            if (fetch_latch)
                ir <= rom_data;
            // Both the ALU and the game accelerator use the same writeback path.
            if (execute)
                exec_result <= op == `OP_BULL_COW ? (score_valid ? score : 16'd0) : alu_result;
        end
    end
endmodule
