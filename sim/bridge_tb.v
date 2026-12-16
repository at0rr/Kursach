`timescale 1ns/1ps

// Request: decimal cycles (1..4096), then decimal key (-1 for no event).
// Response: accepted ready high_cycles led score_mode seg0 seg1 seg2 seg3.
module bridge_tb;
    reg clk = 1'b0, reset = 1'b1;
    reg [3:0] key_data = 4'd0;
    reg key_strobe = 1'b0;
    wire key_ready, led, score_mode, halted, fault;
    wire [6:0] seg0, seg1, seg2, seg3;
    reg [15:0] seed;
    reg [1023:0] line;
    integer status, cycles, key, high_cycles, i;
    reg accepted;

    soc_top #(.ROM_FILE("rom.hex"), .RAM_FILE("ram.mem")) dut (
        .clk(clk), .reset(reset), .key_data_i(key_data), .key_strobe_i(key_strobe),
        .key_ready_o(key_ready), .seed_i(seed), .led_o(led), .score_mode_o(score_mode),
        .seg0_o(seg0), .seg1_o(seg1), .seg2_o(seg2), .seg3_o(seg3),
        .halted(halted), .fault(fault)
    );

    task clock_once;
        begin
            #5 clk = 1'b1;
            #5 clk = 1'b0;
        end
    endtask

    initial begin
        if (!$value$plusargs("seed=%h", seed)) seed = 16'd1;
        if ($test$plusargs("trace")) begin
            $dumpfile("bridge.vcd");
            $dumpvars(0, key_strobe, key_data, key_ready, led, score_mode, seg0, seg1, seg2, seg3);
        end
        clock_once;
        clock_once;
        reset = 1'b0;
        $display("READY");
        $fflush;

        // The host sends bounded batches continuously, including while idle.
        // A whole line is read before scanning to avoid waiting for the next command.
        while ($fgets(line, 32'h80000000) != 0) begin
            status = $sscanf(line, "%d %d", cycles, key);
            if (status != 2 || cycles < 1 || cycles > 4096 || key < -1 || key > 15)
                $fatal(1, "Invalid bridge request");
            accepted = key >= 0 && key_ready;
            key_data = key[3:0];
            key_strobe = accepted;
            high_cycles = 0;
            for (i = 0; i < cycles; i = i + 1) begin
                clock_once;
                key_strobe = 1'b0;
                if (led) high_cycles = high_cycles + 1;
            end
            if (halted || fault) $fatal(1, "Interactive firmware halted, fault=%d", fault);
            $display("STATE %d %d %0d %d %d %02h %02h %02h %02h",
                     accepted, key_ready, high_cycles, led, score_mode, seg0, seg1, seg2, seg3);
            $fflush;
        end
        $finish(0);
    end
endmodule
