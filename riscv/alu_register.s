# Debug: R-type ALU and back-to-back dependencies
.text
.globl main
main:
    addi x1, x0, 20
    addi x2, x0, 6
    add  x3, x1, x2       # 26
    sub  x4, x3, x2       # 20
    and  x5, x4, x2       # 4
    or   x6, x5, x1       # 20
    xor  x7, x6, x2       # 18
    slt  x8, x2, x1       # 1
    sltu x9, x1, x2       # 0
    wfi
