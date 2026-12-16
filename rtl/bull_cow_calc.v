`timescale 1ns/1ps

module bull_cow_calc (
    input  wire [15:0] secret_i,
    input  wire [15:0] guess_i,

    output reg  [15:0] result_o,
    output reg         valid_o
);

    reg [3:0] secret_digit [0:3];
    reg [3:0] guess_digit [0:3];

    reg [3:0] exact_mask;
    reg [3:0] used_guess;

    reg matched;
    reg [3:0] bulls;
    reg [3:0] cows;

    integer i;
    integer j;

    always @* begin
        valid_o = 1'b1;
        result_o = 16'b0;

        exact_mask = 4'b0;
        used_guess = 4'b0;

        bulls = 4'b0;
        cows = 4'b0;
        matched = 1'b0;

        // Разбираем входы на отдельные цифры.
        // Одновременно отмечаем точные совпадения.
        for (i = 0; i < 4; i = i + 1) begin
            secret_digit[i] =
                (secret_i >> (4 * i)) & 4'hf;

            guess_digit[i] =
                (guess_i >> (4 * i)) & 4'hf;

            // В каждой тетраде допустимы только цифры 0–9.
            if (secret_digit[i] > 4'd9 ||
                guess_digit[i] > 4'd9)
                valid_o = 1'b0;

            if (secret_digit[i] == guess_digit[i]) begin
                exact_mask[i] = 1'b1;
                bulls = bulls + 4'd1;
            end
        end

        // Позиции с быками уже заняты.
        used_guess = exact_mask;

        // Считаем коров по оставшимся позициям.
        for (i = 0; i < 4; i = i + 1) begin
            matched = 1'b0;

            if (!exact_mask[i]) begin
                for (j = 0; j < 4; j = j + 1) begin
                    if (!matched &&
                        !used_guess[j] &&
                        secret_digit[i] == guess_digit[j]) begin

                        used_guess[j] = 1'b1;
                        matched = 1'b1;
                        cows = cows + 4'd1;
                    end
                end
            end
        end

        // Младшие 4 бита — быки, следующие 4 — коровы.
        if (valid_o)
            result_o = {8'b0, cows, bulls};
    end

endmodule
