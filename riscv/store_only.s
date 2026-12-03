.data
.align 2
debug_word: .word 0

.text
.globl main
main:
    lui  x10, 0x10010
    addi x1, x0, -1
    sw   x1, 0(x10)
    lw   x2, 0(x10)
    wfi
