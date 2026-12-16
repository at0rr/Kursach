`timescale 1ns/1ps
`include "isa.vh"

module mmio (
    input wire clk, reset, rd, wr,
    input wire [15:0] addr, wdata,
    output reg [15:0] rdata,
    input wire [3:0] key_data_i,
    input wire key_strobe_i,
    output wire key_ready_o,
    input wire [15:0] seed_i,
    output reg led_o, score_mode_o,
    output wire [6:0] seg0_o, seg1_o, seg2_o, seg3_o
);
    reg [3:0] key_data, seg0, seg1, seg2, seg3;
    reg key_valid;
    reg [15:0] tick, seed;

    assign key_ready_o = !reset && !key_valid;

    // a..g, active high. Any non-decimal digit blanks the display.
    function [6:0] segments;
        input [3:0] digit;
        begin
            case (digit)
                4'd0: segments = 7'b1111110;
                4'd1: segments = 7'b0110000;
                4'd2: segments = 7'b1101101;
                4'd3: segments = 7'b1111001;
                4'd4: segments = 7'b0110011;
                4'd5: segments = 7'b1011011;
                4'd6: segments = 7'b1011111;
                4'd7: segments = 7'b1110000;
                4'd8: segments = 7'b1111111;
                4'd9: segments = 7'b1111011;
                default: segments = 7'd0;
            endcase
        end
    endfunction

    assign seg0_o = segments(seg0);
    assign seg1_o = segments(seg1);
    assign seg2_o = segments(seg2);
    assign seg3_o = segments(seg3);

    always @(posedge clk) begin
        if (reset) begin
            tick <= 16'd0;
            seed <= seed_i == 16'd0 ? 16'd1 : seed_i;
            key_data <= 4'd0;
            key_valid <= 1'b0;
            led_o <= 1'b0;
            score_mode_o <= 1'b0;
            seg0 <= 4'hf;
            seg1 <= 4'hf;
            seg2 <= 4'hf;
            seg3 <= 4'hf;
            rdata <= 16'd0;
        end else begin
            tick <= tick + 16'd1;
            if (key_strobe_i && key_ready_o) begin
                key_data <= key_data_i;
                key_valid <= 1'b1;
            end else if (wr && addr == `KEY_ACK && wdata[0]) begin
                key_valid <= 1'b0;
            end

            if (wr) begin
                case (addr)
                    `LED_OUT: led_o <= wdata[0];
                    `SEG0: seg0 <= wdata[3:0];
                    `SEG1: seg1 <= wdata[3:0];
                    `SEG2: seg2 <= wdata[3:0];
                    `SEG3: seg3 <= wdata[3:0];
                    `DISPLAY_MODE: score_mode_o <= wdata[0];
                    default: begin end
                endcase
            end

            if (rd) begin
                case (addr)
                    `KEY_DATA:  rdata <= {12'd0, key_data};
                    `KEY_VALID: rdata <= {15'd0, key_valid};
                    `TICK:      rdata <= tick;
                    `RNG_SEED:  rdata <= seed;
                    default:    rdata <= 16'd0;
                endcase
            end
        end
    end
endmodule
