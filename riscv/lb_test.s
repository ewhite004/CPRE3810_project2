.data
.align 2
debug_byte: .byte 0xFF

.text
.globl main
main:
    lui x10, 0x10010
    lb  x2, 0(x10)
    lbu x3, 0(x10)
    wfi
