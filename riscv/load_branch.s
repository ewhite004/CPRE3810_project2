# Debug: load result consumed by branch; stall plus redirect
.data
.align 2
debug_flag: .word 1
.text
.globl main
main:
    lui x10, 0x10010
    lw x1, 0(x10)
    beq x1, x0, bad      # must see loaded 1, not stale 0
    addi x2, x0, 2
    addi x3, x0, 1
    beq x1, x3, good
    addi x20, x0, 99
good:
    addi x4, x0, 4
    jal x0, done
bad:
    addi x21, x0, 99
done:
    wfi
# x2=2,x4=4,x20=x21=0
