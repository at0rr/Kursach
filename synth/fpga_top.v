`timescale 1ns/1ps

// FPGA target for resource and timing estimates of the game firmware.
// Keep peripherals at the top level so synthesis retains the real I/O paths.
module fpga_top (
    input wire clk, reset,
    input wire [15:0] seed_i,
    input wire [3:0] key_data_i,
    input wire key_strobe_i,
    output wire key_ready_o, led_o, score_mode_o, halted, fault,
    output wire [6:0] seg0_o, seg1_o, seg2_o, seg3_o
);
    soc_top #(.ROM_FILE("build/synth/rom.hex")) soc (
        .clk(clk), .reset(reset), .seed_i(seed_i),
        .key_data_i(key_data_i), .key_strobe_i(key_strobe_i), .key_ready_o(key_ready_o),
        .led_o(led_o), .score_mode_o(score_mode_o), .halted(halted), .fault(fault),
        .seg0_o(seg0_o), .seg1_o(seg1_o), .seg2_o(seg2_o), .seg3_o(seg3_o)
    );
endmodule
