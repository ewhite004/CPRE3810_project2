# Debug: word memory, store-data forwarding and load-use stall
.data
.align 2
debug_words: .space 16
.text
.globl main
main:
    lui  x10, 0x10010     # standard RARS data base
    addi x1, x0, 23
    sw   x1, 0(x10)       # memory[0] = 23
    lw   x2, 0(x10)       # 23
    addi x3, x2, 7        # 30, immediate load-use
    sw   x3, 4(x10)       # memory[4] = 30
    lw   x4, 4(x10)       # 30
    add  x5, x4, x2       # 53
    sw   x5, 8(x10)       # memory[8] = 53
    lw   x6, 8(x10)       # 53
    wfi
