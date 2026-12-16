`timescale 1ns/1ps

module tb_cpu;
    reg clk = 1'b0, reset = 1'b1;
    wire halted, fault;
    integer cycles;
    always #5 clk = ~clk;

    soc_top #(.ROM_FILE("rom.hex"), .RAM_FILE("ram.mem")) dut (
        .clk(clk), .reset(reset), .key_data_i(4'd0), .key_strobe_i(1'b0),
        .seed_i(16'h0001), .halted(halted), .fault(fault)
    );

    initial begin
        repeat (2) @(negedge clk);
        if (dut.pc !== 10'd0 || dut.core.registers.registers[1] !== 16'd0)
            $fatal(1, "Reset must clear PC and register file");
        reset = 1'b0;
        cycles = 0;
        while (!halted && cycles < 400) begin
            @(negedge clk);
            cycles = cycles + 1;
        end
        if (!halted) $fatal(1, "CPU timeout");
        if ($test$plusargs("illegal")) begin
            if (!fault) $fatal(1, "Invalid opcode failed to raise fault");
            $display("PASS invalid opcode halts with fault");
        end else begin
            if (fault || dut.memory.ram[0] !== 16'hffff || dut.memory.ram[2] !== 16'h0022)
                $fatal(1, "ISA or memory smoke test failed");
            $display("PASS ISA, R0, RAM isolation and accelerator writeback");
        end
        if (dut.data_rd || dut.data_wr) $fatal(1, "Halted CPU performed a memory request");
        $finish(0);
    end
endmodule
