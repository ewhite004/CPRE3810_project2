# Debug: shift-immediate and register shift decoding
.text
.globl main
main:
    addi x1, x0, 1
    slli x2, x1, 5        # 32
    srli x3, x2, 2        # 8
    addi x4, x0, -16
    srai x5, x4, 2        # -4
    addi x6, x0, 2
    sll  x7, x1, x6       # 4
    srl  x8, x2, x6       # 8
    sra  x9, x4, x6       # -4
    wfi
