`timescale 1ns/1ps

module tb_sieve #(parameter ROM_BINARY = 0);
    reg clk = 1'b0;
    reg reset = 1'b1;
    wire halted, fault;
    integer n, number, divisor, count, cycles;
    reg is_prime;

    always #5 clk = ~clk;
    localparam ROM_FILE = ROM_BINARY ? "rom.bin" : "rom.hex";
    soc_top #(.ROM_FILE(ROM_FILE), .RAM_FILE("ram.mem"), .ROM_BINARY(ROM_BINARY)) dut (
        .clk(clk), .reset(reset), .key_data_i(4'd0), .key_strobe_i(1'b0),
        .seed_i(16'h0001), .halted(halted), .fault(fault)
    );

    initial begin
        if (!$value$plusargs("n=%d", n)) n = 30;
        if ($test$plusargs("trace")) begin
            $dumpfile("sieve.vcd");
            $dumpvars(0, clk, reset, halted, fault, dut.pc, dut.data_addr,
                      dut.data_rd, dut.data_wr, dut.data_wdata, dut.data_rdata, dut.core.ir);
        end
        repeat (2) @(negedge clk);
        if (dut.memory.ram[0] !== n[15:0]) $fatal(1, "RAM input was not loaded");
        reset = 1'b0;
        cycles = 0;
        while (!halted && cycles < 3000) begin
            @(negedge clk);
            cycles = cycles + 1;
        end
        if (!halted || fault) $fatal(1, "CPU did not finish normally");
        if (dut.memory.ram[0] !== n[15:0]) $fatal(1, "RAM input was overwritten");

        count = 0;
        // Independent expected result: trial division, not a second sieve.
        for (number = 1; number <= n; number = number + 1) begin
            is_prime = number > 1;
            for (divisor = 2; divisor * divisor <= number; divisor = divisor + 1)
                if (number % divisor == 0) is_prime = 1'b0;
            if (dut.memory.ram[number] !== {15'd0, is_prime})
                $fatal(1, "Incorrect RAM[%0d]=%h, expected %0d", number, dut.memory.ram[number], is_prime);
            if (is_prime) count = count + 1;
        end
        if (dut.memory.ram[n+1] !== 16'ha55a) $fatal(1, "Sieve overwrote the end marker");
        $display("PASS sieve N=%0d primes=%0d cycles=%0d", n, count, cycles);
        if (n == 30) begin
            $write("Prime numbers:");
            for (number = 1; number <= n; number = number + 1)
                if (dut.memory.ram[number] == 16'd1) $write(" %0d", number);
            $display("");
        end
        $finish(0);
    end
endmodule
