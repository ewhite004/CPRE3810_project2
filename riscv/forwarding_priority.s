# Debug: newest result wins; both ALU operands; WB bypass
.text
.globl main
main:
    addi x1, x0, 1
    addi x1, x1, 2       # x1=3
    addi x1, x1, 4       # x1=7; newest producer must win
    add  x2, x1, x1      # x2=14; forward both operands
    add  x3, x2, x1      # x3=21
    addi x4, x0, 4
    addi x5, x0, 5
    addi x6, x0, 6
    add  x7, x4, x5      # x7=9; older writeback values
    add  x8, x7, x6      # x8=15
    wfi
