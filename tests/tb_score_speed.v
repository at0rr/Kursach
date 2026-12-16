`timescale 1ns/1ps

module tb_score_speed;
    reg clk = 1'b0, reset = 1'b1;
    wire halted, fault;
    integer cycles;
    reg [15:0] expected;

    always #5 clk = ~clk;
    soc_top #(.ROM_FILE("rom.hex"), .RAM_FILE("ram.mem")) dut (
        .clk(clk), .reset(reset), .key_data_i(4'd0), .key_strobe_i(1'b0),
        .seed_i(16'h0001), .halted(halted), .fault(fault)
    );

    initial begin
        if (!$value$plusargs("expected=%h", expected)) $fatal(1, "Expected result not set");
        repeat (2) @(negedge clk);
        reset = 1'b0;
        cycles = 0;
        while (!halted && cycles < 1000) begin
            @(negedge clk);
            cycles = cycles + 1;
        end
        if (!halted || fault || dut.memory.ram[2] !== expected)
            $fatal(1, "Score failed: got %04h, expected %04h", dut.memory.ram[2], expected);
        $display("PASS score result=%04h cycles=%0d", dut.memory.ram[2], cycles);
        $finish(0);
    end
endmodule
