; N in RAM[0], 1 <= N <= 30. Output flags in RAM[1..N].
; This source is cross-checked against the manually encoded sieve_manual.hex.
        LOAD R1, R0, 0
        LDI  R2, 1
        LDI  R3, 2
        ADDI R4, R1, 1        ; end = N + 1
        STORE R0, R2, 0       ; 1 is not prime
        MOV  R5, R3

init:   BEQ  R5, R4, start
        STORE R2, R5, 0       ; mark initially as prime
        ADDI R5, R5, 1
        JUMP init

start:  MOV  R5, R3          ; p = 2
outer:  BEQ  R5, R4, done
        LOAD R6, R5, 0
        BEQ  R6, R0, next_p   ; skip already marked composites
        ADD  R7, R5, R5       ; m = 2*p

mark:   BLTU R1, R7, next_p
        STORE R0, R7, 0       ; clear composite
        ADD  R7, R7, R5
        JUMP mark

next_p: ADDI R5, R5, 1
        JUMP outer
done:   HALT
