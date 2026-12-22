// SPDX-License-Identifier: MIT
// twoprod (T4 Q2): the sequence "two producers" in a loop of 100 iterations,
//     add a1, t1, t1; add a2, t1, t1; add s0, a1, a2
// The consumer reads a1 at distance 2 and a2 at distance 1. The loop counter
// is written 4 instructions before the branch that reads it, so the branch
// adds no hazard of its own: the only stall of the loop is the consumer's.
// main returns 0 when s0 = 4 * t1, 1 otherwise.

    .text
    .globl main
    .type main, @function
main:
    addi    sp, sp, -16
    sw      ra, 12(sp)
    sw      s0, 8(sp)
    li      t1, 5
    li      t2, 100
    nop
    nop
loop:
    addi    t2, t2, -1
    add     a1, t1, t1
    add     a2, t1, t1
    add     s0, a1, a2
    bnez    t2, loop
    li      a1, 20
    bne     s0, a1, 1f
    la      a0, ok
    call    puts
    li      a0, 0
    j       2f
1:
    la      a0, bad
    call    puts
    li      a0, 1
2:
    lw      s0, 8(sp)
    lw      ra, 12(sp)
    addi    sp, sp, 16
    ret
    .size main, . - main

    .section .rodata
ok:
    .string "twoprod: 100 iterations, 5 + 5 + 5 + 5 = 20"
bad:
    .string "twoprod: wrong sum"
