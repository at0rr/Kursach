; 16 phases of 256 TICK cycles. R1 is the requested duty (0..16).
; R8 holds the duty for this period. LED_OUT is written in software.
.equ IO,       0xf000
.equ KEY_DATA, 0
.equ VALID,    1
.equ ACK,      2
.equ LED,      3
.equ TICK,     4
.equ PLUS,     10
.equ MINUS,    11
.equ PHASES,   16
.equ SLOT,     256

        LDI R10, IO
        LDI R1, 8              ; start at 50%
        LDI R5, PHASES
        LDI R6, 1
        LDI R7, PLUS
        LDI R9, 0x8000
        LDI R11, MINUS
        LOAD R3, R10, TICK
        ADDI R3, R3, SLOT      ; first deadline

period: MOV R2, R0             ; phase = 0
        MOV R8, R1             ; apply changes only at period boundary

wait:   LOAD R4, R10, TICK
        SUB R4, R4, R3         ; unsigned modulo-65536 distance
        BLTU R4, R9, output    ; due iff now - deadline < half range
        JUMP wait

output: BLTU R2, R8, on
        MOV R4, R0
        JUMP write_led
on:     MOV R4, R6
        JUMP write_led
write_led:
        STORE R4, R10, LED
        ADDI R3, R3, SLOT

        LOAD R4, R10, VALID
        BEQ R4, R0, advance
        LOAD R4, R10, KEY_DATA
        STORE R6, R10, ACK
        BEQ R4, R7, plus
        BEQ R4, R11, minus
        JUMP advance

plus:   BEQ R1, R5, advance
        ADDI R1, R1, 1
        JUMP advance
minus:  BEQ R1, R0, advance
        ADDI R1, R1, -1

advance:
        ADDI R2, R2, 1
        BEQ R2, R5, period
        JUMP wait
