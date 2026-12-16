`timescale 1ns/1ps

module tb_bull_cow_calc;

    reg [15:0] secret;
    reg [15:0] guess;

    wire [15:0] result;
    wire valid;

    integer file_id;
    integer status;
    integer count;

    integer expected_bulls;
    integer expected_cows;
    integer expected_valid;

    bull_cow_calc dut (
        .secret_i(secret),
        .guess_i(guess),
        .result_o(result),
        .valid_o(valid)
    );

    initial begin
        secret = 0;
        guess = 0;
        count = 0;

        // Запись сигналов для просмотра временных диаграмм.
        $dumpfile("bull_cow_calc.vcd");
        $dumpvars(0, tb_bull_cow_calc);

        file_id = $fopen("test_vectors.txt", "r");

        if (file_id == 0)
            $fatal(1, "Cannot open test_vectors.txt");

        while (!$feof(file_id)) begin
            status = $fscanf(
                file_id,
                "%h %h %d %d %d\n",
                secret,
                guess,
                expected_bulls,
                expected_cows,
                expected_valid
            );

            if (status != 5)
                $fatal(1, "Malformed test vector");

            #1;

            if (
                valid !== expected_valid[0] ||
                result[3:0] !== expected_bulls[3:0] ||
                result[7:4] !== expected_cows[3:0] ||
                result[15:8] !== 8'b0
            )
                $fatal(
                    1,
                    "Mismatch secret=%h guess=%h result=%h valid=%b",
                    secret,
                    guess,
                    result,
                    valid
                );

            count = count + 1;

            // В диаграмму сохраняем только первые 8 случаев.
            if (count == 8)
                $dumpoff;
        end

        $fclose(file_id);

        $display("PASS RTL: %0d vectors", count);
        $finish;
    end

endmodule
