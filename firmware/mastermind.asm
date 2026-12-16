; R1 secret, R2 guess, R3 digit count, R11 nonzero PRNG state.
; Keypad 0..9, 12=Enter, 13=Backspace, 14=new round.
; The display echoes input, then shows [0, bulls, 0, cows]. LED signals victory.
.equ IO,       0xf000
.equ KEY_DATA, 0
.equ VALID,    1
.equ ACK,      2
.equ LED,      3
.equ SEED,     5
.equ FIRST,    16
.equ MODE,     20
.equ ENTER,    12
.equ BACK,     13
.equ RESET,    14

        LDI  R8, IO
        LDI  R7, 1
        LDI  R9, 15
        LDI  R10, 4
        LDI  R12, 10
        LDI  R13, ENTER
        LDI  R14, BACK
        LDI  R15, RESET
        LOAD R11, R8, SEED

new_round:
        STORE R0, R8, LED
        STORE R0, R8, MODE
        STORE R9, R8, FIRST
        STORE R9, R8, 17
        STORE R9, R8, 18
        STORE R9, R8, 19
        MOV R1, R0
        MOV R3, R0

next_digit:
        SHL R5, R11, 7        ; xorshift16, with rejection of nibbles A..F
        XOR R11, R11, R5
        SHR R5, R11, 9
        XOR R11, R11, R5
        SHL R5, R11, 8
        XOR R11, R11, R5
        AND R5, R11, R9
        BLTU R5, R12, pack
        JUMP next_digit
pack:   SHL R1, R1, 4
        OR R1, R1, R5
        ADDI R3, R3, 1
        BNE R3, R10, next_digit
        MOV R2, R0
        MOV R3, R0

poll:   LOAD R4, R8, VALID
        BEQ R4, R0, poll
        LOAD R4, R8, KEY_DATA
        STORE R7, R8, ACK
        BEQ R4, R15, new_round
        BEQ R4, R13, submit
        BEQ R4, R14, erase
        BLTU R4, R12, digit
        JUMP poll

digit:  BEQ R3, R10, poll
        BNE R3, R0, append
        STORE R0, R8, MODE
        STORE R9, R8, FIRST    ; clear the previous score on first digit
        STORE R9, R8, 17
        STORE R9, R8, 18
        STORE R9, R8, 19
append: SHL R2, R2, 4
        OR R2, R2, R4
        ADD R6, R8, R3
        STORE R4, R6, FIRST
        ADDI R3, R3, 1
        JUMP poll

erase:  BEQ R3, R0, poll
        SHR R2, R2, 4
        ADDI R3, R3, -1
        ADD R6, R8, R3
        STORE R9, R6, FIRST
        JUMP poll

submit: BNE R3, R10, poll
        BULL_COW_CALC R6, R1, R2
        AND R4, R6, R9         ; bulls in bits [3:0]
        SHR R5, R6, 4          ; cows in bits [7:4]
        STORE R0, R8, FIRST
        STORE R4, R8, 17
        STORE R0, R8, 18
        STORE R5, R8, 19
        STORE R7, R8, MODE
        MOV R2, R0
        MOV R3, R0
        BNE R4, R10, poll
        STORE R7, R8, LED

won:    LOAD R4, R8, VALID
        BEQ R4, R0, won
        LOAD R4, R8, KEY_DATA
        STORE R7, R8, ACK
        BEQ R4, R13, new_round
        BEQ R4, R15, new_round
        JUMP won
