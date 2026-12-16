; Failures become an invalid opcode. Signatures are read by tb_cpu.v.
        LDI R0, 7
        BNE R0, R1, fail
        LDI R1, -1
        LDI R2, 1
        ADD R3, R1, R2
        BNE R3, R0, fail
        SUB R3, R0, R2
        BNE R3, R1, fail
        AND R3, R1, R2
        BNE R3, R2, fail
        OR  R3, R1, R2
        BNE R3, R1, fail
        XOR R3, R1, R1
        BNE R3, R0, fail
        NOT R3, R2
        ADDI R3, R3, 1
        BNE R3, R1, fail
        SHL R3, R2, 15
        LDI R4, 0x8000
        BNE R3, R4, fail
        SHR R3, R3, 15
        BNE R3, R2, fail
        BLTU R1, R3, fail      ; comparison is unsigned
        BEQ R1, R2, fail
        BEQ R1, R1, ram
        JUMP fail

ram:    STORE R1, R2, -1      ; RAM[0] = 0xffff
        LOAD R5, R0, 0
        BNE R5, R1, fail
        LDI R6, 0x100
        STORE R2, R6, 0        ; unmapped address
        LOAD R5, R6, 0
        BNE R5, R0, fail
        LOAD R5, R0, 0
        BNE R5, R1, fail
        LDI R6, 0xf000
        LOAD R5, R6, 8        ; unmapped MMIO also returns zero
        BNE R5, R0, fail

        LDI R4, 0x1122
        LDI R5, 0x1212
        BULL_COW_CALC R7, R4, R5
        LDI R6, 0x0022
        BNE R7, R6, fail
        STORE R7, R0, 2
        LDI R5, 0x11a2
        BULL_COW_CALC R7, R4, R5
        BNE R7, R0, fail
        HALT

fail:   .word 0xff000000
