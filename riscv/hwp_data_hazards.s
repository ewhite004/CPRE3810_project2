# hwp: RAW forwarding, load-use stall, store data forwarding, WB bypass, x0 checks
.data
.align 2
hwp_buffer: .space 12    # hwp: Reserve three writable words in the RARS data segment
.text
.globl main
main:
    addi x1, x0, 7
    addi x2, x1, 5          # EX/MEM -> EX: x2 = 12
    add  x3, x2, x1         # newest MEM and older WB: x3 = 19
    add  x4, x3, x2         # both operands forwarded: x4 = 31
    # changed: Use a valid RARS data-segment address instead of unmapped address 128
    lui  x5, 0x10010       # x5 = 0x10010000, RARS default data-segment base
    sw   x4, 0(x5)          # store-data dependency: mem[hwp_buffer+0] = 31
    lw   x6, 0(x5)          # x6 = 31
    addi x7, x6, 9         # load-use stall: x7 = 40
    add  x8, x7, x6        # x8 = 71
    sw   x8, 4(x5)         # mem[hwp_buffer+4] = 71
    lw   x9, 4(x5)         # x9 = 71
    sw   x9, 8(x5)         # load-to-store dependency: mem[hwp_buffer+8] = 71
    lw   x10, 8(x5)        # x10 = 71
    addi x0, x10, 99       # x0 must remain zero
    addi x11, x0, 1        # x11 = 1
    wfi
