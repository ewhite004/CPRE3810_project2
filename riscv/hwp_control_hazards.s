# hwp: Taken/not-taken branches, jal and jalr wrong-path squash
.text
.globl main
main:
    addi x1, x0, 5
    addi x2, x0, 5
    beq  x1, x2, equal
    addi x10, x0, 99       # wrong path: must be squashed
 equal:
    bne  x1, x2, bad
    addi x11, x0, 11       # not-taken branch
    jal  x3, jumped
    addi x12, x0, 99       # wrong path: must be squashed
 jumped:
    addi x13, x0, 13
    la   x4, after_jalr
    jalr x5, 0(x4)
    addi x14, x0, 99       # wrong path: must be squashed
 after_jalr:
    addi x15, x0, 15
    jal x0, done
 bad:
    addi x16, x0, 99       # should never execute
 done:
    wfi
# Expected x10=x12=x14=x16=0, x11=11, x13=13, x15=15.
# Expected x3 and x5 hold nonzero return addresses.
