# Debug: I-type arithmetic, negative immediates, x0
.text
.globl main
main:
    addi x1, x0, 10
    addi x2, x1, -3       # 7; RAW
    andi x3, x2, 6        # 6
    ori  x4, x3, 8        # 14
    xori x5, x4, 3        # 13
    slti x6, x2, 8        # 1
    sltiu x7, x2, 6       # 0
    addi x0, x1, 100      # must not modify x0
    addi x8, x0, 1        # 1
    wfi
