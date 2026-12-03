# Debug: BEQ/BNE/BLT/BGE/BLTU/BGEU and flushes
.text
.globl main
main:
    addi x1, x0, -1
    addi x2, x0, 1
    beq  x1, x2, bad
    bne  x1, x2, bne_ok
    addi x20, x0, 99
bne_ok:
    blt  x1, x2, blt_ok
    addi x21, x0, 99
blt_ok:
    bge  x2, x1, bge_ok
    addi x22, x0, 99
bge_ok:
    bltu x2, x1, bltu_ok
    addi x23, x0, 99
bltu_ok:
    bgeu x1, x2, bgeu_ok
    addi x24, x0, 99
bgeu_ok:
    addi x25, x0, 25
    jal x0, done
bad:
    addi x26, x0, 99
done:
    wfi
# x20..x24,x26=0; x25=25
