# Debug: LUI, AUIPC, JAL link, JALR target and flush
.text
.globl main
main:
    lui  x1, 0x12345     # 0x12345000
    auipc x2, 0          # address of this auipc instruction
    jal  x3, target
    addi x20, x0, 99     # squashed
target:
    addi x4, x0, 4
    la   x5, destination
    jalr x6, 0(x5)
    addi x21, x0, 99     # squashed
destination:
    addi x7, x0, 7
    wfi
# x20=x21=0; x3 and x6 hold return addresses
