; Baseline for valid BCD inputs. RAM[16..25] and RAM[32..41] start at zero.
; Count exact matches and build two histograms of the remaining digits.
        LOAD R1, R0, 0
        LOAD R2, R0, 1
        LDI R9, 15
        LDI R10, 4
        MOV R3, R0            ; bulls
        MOV R4, R0            ; cows
        MOV R5, R0

digit:  AND R6, R1, R9
        AND R7, R2, R9
        BEQ R6, R7, exact
        LOAD R8, R6, 16
        ADDI R8, R8, 1
        STORE R8, R6, 16
        LOAD R8, R7, 32
        ADDI R8, R8, 1
        STORE R8, R7, 32
        JUMP advance
exact:  ADDI R3, R3, 1
advance:
        SHR R1, R1, 4
        SHR R2, R2, 4
        ADDI R5, R5, 1
        BNE R5, R10, digit

        MOV R5, R0
        LDI R10, 10
bucket: LOAD R6, R5, 16
        LOAD R7, R5, 32
        BLTU R6, R7, smaller
        MOV R6, R7
smaller:
        ADD R4, R4, R6
        ADDI R5, R5, 1
        BNE R5, R10, bucket

        SHL R4, R4, 4
        OR R4, R4, R3
        STORE R4, R0, 2
        HALT
