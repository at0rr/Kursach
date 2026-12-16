`ifndef KURSACH_ISA_VH
`define KURSACH_ISA_VH

`define OP_HALT     8'h00
`define OP_LDI      8'h01
`define OP_ADD      8'h02
`define OP_SUB      8'h03
`define OP_AND      8'h04
`define OP_OR       8'h05
`define OP_XOR      8'h06
`define OP_NOT      8'h07
`define OP_ADDI     8'h08
`define OP_SHL      8'h09
`define OP_SHR      8'h0a
`define OP_LOAD     8'h10
`define OP_STORE    8'h11
`define OP_JUMP     8'h20
`define OP_BEQ      8'h21
`define OP_BNE      8'h22
`define OP_BLTU     8'h23
`define OP_BULL_COW 8'h30

`define KEY_DATA    16'hf000
`define KEY_VALID   16'hf001
`define KEY_ACK     16'hf002
`define LED_OUT     16'hf003
`define TICK        16'hf004
`define RNG_SEED    16'hf005
`define SEG0        16'hf010
`define SEG1        16'hf011
`define SEG2        16'hf012
`define SEG3        16'hf013
`define DISPLAY_MODE 16'hf014

`endif
