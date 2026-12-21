// SPDX-License-Identifier: MIT
// quiz-arith: write the routines of Problem C of the quiz here, in RV32I
// assembly. The contracts are in quiz-arith.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
//
// Only caller-saved registers (a0-a7, t0-t6) are used, plus a 32-byte stack
// frame in mulu and qmul15 (sp comes back as it was).  Most of the code is
// straight-line: loops are fully unrolled so that the only taken branches are
// a few dispatch branches and the data-dependent ones.

    .text

# ---------------------------------------------------------------------------
# mulu: radix 8.  The smaller operand is the multiplier (a1); the eight
# multiples of the other one go in a table on the stack.  Every 3-bit group
# of the multiplier then costs a lookup and a shift: T[group g] << 3g, and
# the terms are added in a tree.  A short tree of branches on the size of
# the multiplier picks a fully unrolled chain that starts at (or just above)
# its top group.  The order of the instructions is chosen so that a result
# is not used in the next two instructions (a load's: three).
# ---------------------------------------------------------------------------
    .globl quiz_mulu
    .type quiz_mulu, @function
quiz_mulu:                      # a0 = a * b modulo 2^32, a = a0, b = a1
    bltu    a0, a1, .Lmul_swap  # want a1 = the smaller one
.Lmul_go:
    slli    t1, a0, 1
    slli    t3, a0, 2
    addi    sp, sp, -32
    add     t2, t1, a0
    add     t4, t3, a0
    add     t5, t1, t3
    add     t6, t2, t3
    sw      zero, 0(sp)
    sw      a0, 4(sp)
    sw      t1, 8(sp)
    sw      t2, 12(sp)
    sw      t3, 16(sp)
    sw      t4, 20(sp)
    sw      t5, 24(sp)
    sw      t6, 28(sp)
    srli    t0, a1, 18
    srli    a2, a1, 24
    srli    a3, a1, 12
    srli    a4, a1, 6
    beqz    t0, .Lmul_0_2
    beqz    a2, .Lmul_3_3
    srli    t1, a1, 1
    srli    t2, a1, 4
    srli    t3, a1, 7
    srli    t4, a1, 10
    srli    t5, a1, 13
    srli    t6, a1, 16
    srli    a2, a1, 19
    slli    t0, a1, 2
    andi    t1, t1, 28
    andi    t2, t2, 28
    andi    t3, t3, 28
    andi    t4, t4, 28
    andi    t5, t5, 28
    andi    t6, t6, 28
    andi    a2, a2, 28
    srli    a3, a1, 22
    srli    a4, a1, 25
    andi    t0, t0, 28
    add     t1, t1, sp
    add     t2, t2, sp
    add     t3, t3, sp
    add     t4, t4, sp
    add     t5, t5, sp
    add     t6, t6, sp
    add     a2, a2, sp
    andi    a3, a3, 28
    andi    a4, a4, 28
    srli    a5, a1, 28
    add     t0, t0, sp
    lw      t1, 0(t1)
    lw      t2, 0(t2)
    lw      t3, 0(t3)
    lw      t4, 0(t4)
    lw      t5, 0(t5)
    lw      t6, 0(t6)
    lw      a2, 0(a2)
    add     a3, a3, sp
    add     a4, a4, sp
    andi    a5, a5, 28
    lw      t0, 0(t0)
    lw      a3, 0(a3)
    lw      a4, 0(a4)
    add     a5, a5, sp
    slli    t1, t1, 3
    slli    t2, t2, 6
    slli    t3, t3, 9
    slli    t4, t4, 12
    slli    t5, t5, 15
    slli    t6, t6, 18
    slli    a2, a2, 21
    lw      a5, 0(a5)
    slli    a3, a3, 24
    slli    a4, a4, 27
    add     t0, t0, t1
    add     t2, t2, t3
    add     t4, t4, t5
    add     t6, t6, a2
    slli    a5, a5, 30
    add     a3, a3, a4
    add     t0, t0, t2
    add     t4, t4, t6
    add     a3, a3, a5
    addi    sp, sp, 32
    add     t0, t0, t4
    add     a0, t0, a3
    ret
.Lmul_3_3:
    srli    t1, a1, 1
    srli    t2, a1, 4
    srli    t3, a1, 7
    srli    t4, a1, 10
    srli    t5, a1, 13
    srli    t6, a1, 16
    srli    a2, a1, 19
    slli    t0, a1, 2
    andi    t1, t1, 28
    andi    t2, t2, 28
    andi    t3, t3, 28
    andi    t4, t4, 28
    andi    t5, t5, 28
    andi    t6, t6, 28
    andi    a2, a2, 28
    andi    t0, t0, 28
    add     t1, t1, sp
    add     t2, t2, sp
    add     t3, t3, sp
    add     t4, t4, sp
    add     t5, t5, sp
    add     t6, t6, sp
    add     a2, a2, sp
    add     t0, t0, sp
    lw      t1, 0(t1)
    lw      t2, 0(t2)
    lw      t3, 0(t3)
    lw      t4, 0(t4)
    lw      t5, 0(t5)
    lw      t6, 0(t6)
    lw      a2, 0(a2)
    lw      t0, 0(t0)
    slli    t1, t1, 3
    slli    t2, t2, 6
    slli    t3, t3, 9
    slli    t4, t4, 12
    slli    t5, t5, 15
    slli    t6, t6, 18
    slli    a2, a2, 21
    add     t0, t0, t1
    add     t2, t2, t3
    add     t4, t4, t5
    add     t6, t6, a2
    add     t0, t0, t2
    addi    sp, sp, 32
    add     t4, t4, t6
    add     a0, t0, t4
    ret
.Lmul_0_2:
    beqz    a3, .Lmul_0_1
    srli    t1, a1, 1
    srli    t2, a1, 4
    srli    t3, a1, 7
    slli    t0, a1, 2
    andi    t1, t1, 28
    andi    t2, t2, 28
    andi    t3, t3, 28
    srli    t4, a1, 10
    srli    t5, a1, 13
    andi    t0, t0, 28
    add     t1, t1, sp
    add     t2, t2, sp
    add     t3, t3, sp
    andi    t4, t4, 28
    andi    t5, t5, 28
    add     t0, t0, sp
    lw      t1, 0(t1)
    lw      t2, 0(t2)
    lw      t3, 0(t3)
    add     t4, t4, sp
    add     t5, t5, sp
    lw      t0, 0(t0)
    lw      t4, 0(t4)
    lw      t5, 0(t5)
    slli    t1, t1, 3
    slli    t2, t2, 6
    slli    t3, t3, 9
    slli    t4, t4, 12
    slli    t5, t5, 15
    add     t0, t0, t1
    add     t2, t2, t3
    add     t4, t4, t5
    addi    sp, sp, 32
    add     t0, t0, t2
    add     a0, t0, t4
    ret
.Lmul_0_1:
    beqz    a4, .Lmul_0_0
    srli    t1, a1, 1
    srli    t2, a1, 4
    srli    t3, a1, 7
    slli    t0, a1, 2
    andi    t1, t1, 28
    andi    t2, t2, 28
    andi    t3, t3, 28
    andi    t0, t0, 28
    add     t1, t1, sp
    add     t2, t2, sp
    add     t3, t3, sp
    add     t0, t0, sp
    lw      t1, 0(t1)
    lw      t2, 0(t2)
    lw      t3, 0(t3)
    lw      t0, 0(t0)
    slli    t1, t1, 3
    slli    t2, t2, 6
    slli    t3, t3, 9
    add     t0, t0, t1
    addi    sp, sp, 32
    add     t2, t2, t3
    add     a0, t0, t2
    ret
.Lmul_0_0:
    srli    t1, a1, 1
    slli    t0, a1, 2
    andi    t1, t1, 28
    andi    t0, t0, 28
    add     t1, t1, sp
    add     t0, t0, sp
    addi    sp, sp, 32
    lw      t1, 0(t1)
    lw      t0, 0(t0)
    slli    t1, t1, 3
    add     a0, t0, t1
    ret
.Lmul_swap:
    mv      t0, a0
    mv      a0, a1
    mv      a1, t0
    j       .Lmul_go
    .size quiz_mulu, .-quiz_mulu

# ---------------------------------------------------------------------------
# qmul15: a * b = (-a) * (-b), so make b >= 0 (at most 2^15, 16 bits) and
# keep a signed: the low 32 bits of the product are the signed product p
# (|p| <= 2^30).  Then round p itself: a tie goes away from zero when
#   p >= 0: (p + 0x4000) >> 15        p < 0: (p + 0x3FFF) >> 15 (arithmetic)
# p < 0 only if a < 0 (and when a < 0 but b = 0, p + 0x3FFF still gives 0),
# so 0x4000 + (a >> 31) is known before the product and joins its terms.
# Same table and chains as mulu, same scheduling.
# ---------------------------------------------------------------------------
    .globl quiz_qmul15
    .type quiz_qmul15, @function
quiz_qmul15:                    # a0 = a * b in Q15, rounded, a tie away from zero
    srai    t0, a1, 31
    lui     a7, 4
    addi    sp, sp, -32
    xor     a0, a0, t0
    xor     a1, a1, t0
    sw      zero, 0(sp)
    sub     a0, a0, t0
    sub     a1, a1, t0
    slli    t1, a0, 1
    slli    t3, a0, 2
    srai    t0, a0, 31
    add     t2, t1, a0
    add     t4, t3, a0
    add     t5, t1, t3
    add     t6, t2, t3
    add     a7, a7, t0
    sw      a0, 4(sp)
    sw      t1, 8(sp)
    sw      t2, 12(sp)
    sw      t3, 16(sp)
    sw      t4, 20(sp)
    sw      t5, 24(sp)
    sw      t6, 28(sp)
    srli    a2, a1, 15
    srli    a3, a1, 12
    beqz    a2, .Lq_0_1
    srli    t1, a1, 1
    srli    t2, a1, 4
    srli    t3, a1, 7
    srli    t4, a1, 10
    srli    t5, a1, 13
    slli    t0, a1, 2
    andi    t1, t1, 28
    andi    t2, t2, 28
    andi    t3, t3, 28
    andi    t4, t4, 28
    andi    t5, t5, 28
    andi    t0, t0, 28
    add     t1, t1, sp
    add     t2, t2, sp
    add     t3, t3, sp
    add     t4, t4, sp
    add     t5, t5, sp
    add     t0, t0, sp
    lw      t1, 0(t1)
    lw      t2, 0(t2)
    lw      t3, 0(t3)
    lw      t4, 0(t4)
    lw      t5, 0(t5)
    lw      t0, 0(t0)
    slli    t1, t1, 3
    slli    t2, t2, 6
    slli    t3, t3, 9
    slli    t4, t4, 12
    slli    t5, t5, 15
    add     t0, t0, t1
    add     t2, t2, t3
    add     t4, t4, t5
    addi    sp, sp, 32
    add     t0, t0, t2
    add     t4, t4, a7
    add     a0, t0, t4
    srai    a0, a0, 15
    ret
.Lq_0_1:
    beqz    a3, .Lq_0_0
    srli    t1, a1, 1
    srli    t2, a1, 4
    srli    t3, a1, 7
    slli    t0, a1, 2
    andi    t1, t1, 28
    andi    t2, t2, 28
    andi    t3, t3, 28
    srli    t4, a1, 10
    andi    t0, t0, 28
    add     t1, t1, sp
    add     t2, t2, sp
    add     t3, t3, sp
    andi    t4, t4, 28
    add     t0, t0, sp
    lw      t1, 0(t1)
    lw      t2, 0(t2)
    lw      t3, 0(t3)
    add     t4, t4, sp
    lw      t0, 0(t0)
    slli    t1, t1, 3
    lw      t4, 0(t4)
    slli    t2, t2, 6
    slli    t3, t3, 9
    add     t0, t0, t1
    slli    t4, t4, 12
    add     t2, t2, t3
    addi    sp, sp, 32
    add     t4, t4, a7
    add     t0, t0, t2
    add     a0, t0, t4
    srai    a0, a0, 15
    ret
.Lq_0_0:
    srli    t1, a1, 1
    srli    t2, a1, 4
    srli    t3, a1, 7
    slli    t0, a1, 2
    andi    t1, t1, 28
    andi    t2, t2, 28
    andi    t3, t3, 28
    andi    t0, t0, 28
    add     t1, t1, sp
    add     t2, t2, sp
    add     t3, t3, sp
    add     t0, t0, sp
    lw      t1, 0(t1)
    lw      t2, 0(t2)
    lw      t3, 0(t3)
    lw      t0, 0(t0)
    slli    t1, t1, 3
    slli    t2, t2, 6
    slli    t3, t3, 9
    add     t0, t0, t1
    addi    sp, sp, 32
    add     t2, t2, t3
    add     t0, t0, t2
    add     a0, t0, a7
    srai    a0, a0, 15
    ret
    .size quiz_qmul15, .-quiz_qmul15

# ---------------------------------------------------------------------------
# udivmod: restoring division, fully unrolled.  A binary search (16, 8, 4,
# 2, 1) finds the largest k with d << k <= n, comparing d << k against n >> s
# so nothing overflows; it also moves a pointer back k blocks.  The jump
# then runs exactly k + 1 blocks of 4 instructions (16 bytes each):
#     bltu n, D, 1f ; sub n, n, D ; ori q, q, bit ; 1: srli D, D, 1
# Quotient bits 0-10 go in a2, 11-21 in a3, 22-31 in a4 (ori takes 11 bits).
# ---------------------------------------------------------------------------
    .globl quiz_udivmod
    .type quiz_udivmod, @function
quiz_udivmod:                   # a0 = n / d, a1 = n % d (unsigned, d != 0)
    mv      t0, a1              # t0 = D = d << k
    li      a2, 0
    li      a3, 0
    li      a4, 0
.Ldiv_pc:
    auipc   t3, %pcrel_hi(.Ldiv_b0) # t3 = the block for k = 0
    addi    t3, t3, %pcrel_lo(.Ldiv_pc)
    srli    t1, a0, 16
    bltu    t1, t0, 1f
    slli    t0, t0, 16
    addi    t3, t3, -256
1:
    srli    t1, a0, 8
    bltu    t1, t0, 1f
    slli    t0, t0, 8
    addi    t3, t3, -128
1:
    srli    t1, a0, 4
    bltu    t1, t0, 1f
    slli    t0, t0, 4
    addi    t3, t3, -64
1:
    srli    t1, a0, 2
    bltu    t1, t0, 1f
    slli    t0, t0, 2
    addi    t3, t3, -32
1:
    srli    t1, a0, 1
    bltu    t1, t0, 1f
    slli    t0, t0, 1
    addi    t3, t3, -16
1:
    jr      t3
    bltu    a0, t0, 1f          # bit 31
    sub     a0, a0, t0
    ori     a4, a4, 512
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 30
    sub     a0, a0, t0
    ori     a4, a4, 256
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 29
    sub     a0, a0, t0
    ori     a4, a4, 128
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 28
    sub     a0, a0, t0
    ori     a4, a4, 64
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 27
    sub     a0, a0, t0
    ori     a4, a4, 32
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 26
    sub     a0, a0, t0
    ori     a4, a4, 16
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 25
    sub     a0, a0, t0
    ori     a4, a4, 8
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 24
    sub     a0, a0, t0
    ori     a4, a4, 4
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 23
    sub     a0, a0, t0
    ori     a4, a4, 2
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 22
    sub     a0, a0, t0
    ori     a4, a4, 1
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 21
    sub     a0, a0, t0
    ori     a3, a3, 1024
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 20
    sub     a0, a0, t0
    ori     a3, a3, 512
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 19
    sub     a0, a0, t0
    ori     a3, a3, 256
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 18
    sub     a0, a0, t0
    ori     a3, a3, 128
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 17
    sub     a0, a0, t0
    ori     a3, a3, 64
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 16
    sub     a0, a0, t0
    ori     a3, a3, 32
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 15
    sub     a0, a0, t0
    ori     a3, a3, 16
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 14
    sub     a0, a0, t0
    ori     a3, a3, 8
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 13
    sub     a0, a0, t0
    ori     a3, a3, 4
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 12
    sub     a0, a0, t0
    ori     a3, a3, 2
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 11
    sub     a0, a0, t0
    ori     a3, a3, 1
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 10
    sub     a0, a0, t0
    ori     a2, a2, 1024
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 9
    sub     a0, a0, t0
    ori     a2, a2, 512
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 8
    sub     a0, a0, t0
    ori     a2, a2, 256
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 7
    sub     a0, a0, t0
    ori     a2, a2, 128
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 6
    sub     a0, a0, t0
    ori     a2, a2, 64
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 5
    sub     a0, a0, t0
    ori     a2, a2, 32
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 4
    sub     a0, a0, t0
    ori     a2, a2, 16
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 3
    sub     a0, a0, t0
    ori     a2, a2, 8
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 2
    sub     a0, a0, t0
    ori     a2, a2, 4
1:
    srli    t0, t0, 1
    bltu    a0, t0, 1f          # bit 1
    sub     a0, a0, t0
    ori     a2, a2, 2
1:
    srli    t0, t0, 1
.Ldiv_b0:
    bltu    a0, t0, 1f          # bit 0
    sub     a0, a0, t0
    ori     a2, a2, 1
1:
    srli    t0, t0, 1
    mv      a1, a0
    slli    a3, a3, 11
    slli    a4, a4, 22
    or      a0, a2, a3
    or      a0, a0, a4
    ret
    .size quiz_udivmod, .-quiz_udivmod

# ---------------------------------------------------------------------------
# isqrt: digit by digit, fully unrolled.  A binary search (8, 4, 2, 1 powers
# of four) finds bit = 4^m, the largest power of four <= x (m = 0 for x = 0,
# which then gives 0 r 0), and moves a pointer back m blocks of 24 bytes.
# Each block:  t = r + bit; r >>= 1; if (x >= t) { x -= t; r += bit; }
# For bit <= 1024 the bit is an immediate; above, it is in t0.  Blocks
# that need no sixth instruction end with a nop on the subtracting path,
# so that every block has the same size.
# What is left of x at the end is the remainder.
# ---------------------------------------------------------------------------
    .globl quiz_isqrt
    .type quiz_isqrt, @function
quiz_isqrt:                     # a0 = floor(sqrt(x)), a1 = x - a0 * a0
    mv      a1, a0              # a1 = x, then the remainder
    li      a0, 0               # a0 = root
    li      t0, 1               # t0 = bit
.Lsq_pc:
    auipc   t3, %pcrel_hi(.Lsq_b0)  # t3 = the block for m = 0
    addi    t3, t3, %pcrel_lo(.Lsq_pc)
    slli    t1, t0, 16
    bltu    a1, t1, 1f
    mv      t0, t1
    addi    t3, t3, -192
1:
    slli    t1, t0, 8
    bltu    a1, t1, 1f
    mv      t0, t1
    addi    t3, t3, -96
1:
    slli    t1, t0, 4
    bltu    a1, t1, 1f
    mv      t0, t1
    addi    t3, t3, -48
1:
    slli    t1, t0, 2
    bltu    a1, t1, 1f
    mv      t0, t1
    addi    t3, t3, -24
1:
    jr      t3
    add     t1, a0, t0          # bit = 4^15
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t0
1:
    srli    t0, t0, 2
    add     t1, a0, t0          # bit = 4^14
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t0
1:
    srli    t0, t0, 2
    add     t1, a0, t0          # bit = 4^13
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t0
1:
    srli    t0, t0, 2
    add     t1, a0, t0          # bit = 4^12
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t0
1:
    srli    t0, t0, 2
    add     t1, a0, t0          # bit = 4^11
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t0
1:
    srli    t0, t0, 2
    add     t1, a0, t0          # bit = 4^10
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t0
1:
    srli    t0, t0, 2
    add     t1, a0, t0          # bit = 4^9
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t0
1:
    srli    t0, t0, 2
    add     t1, a0, t0          # bit = 4^8
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t0
1:
    srli    t0, t0, 2
    add     t1, a0, t0          # bit = 4^7
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t0
1:
    srli    t0, t0, 2
    add     t1, a0, t0          # bit = 4^6
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t0
    nop
1:
    addi    t1, a0, 1024          # bit = 4^5
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    addi    a0, a0, 1024
    nop
1:
    addi    t1, a0, 256          # bit = 4^4
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    addi    a0, a0, 256
    nop
1:
    addi    t1, a0, 64          # bit = 4^3
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    addi    a0, a0, 64
    nop
1:
    addi    t1, a0, 16          # bit = 4^2
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    addi    a0, a0, 16
    nop
1:
    addi    t1, a0, 4          # bit = 4^1
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    addi    a0, a0, 4
    nop
1:
.Lsq_b0:
    addi    t1, a0, 1          # bit = 4^0
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    addi    a0, a0, 1
    nop
1:
    ret
    .size quiz_isqrt, .-quiz_isqrt

# ---------------------------------------------------------------------------
# smin: one compare and branch is cheaper than any branch-free sequence.
# (Branch-free, 5 instructions:  slt t0,a0,a1; neg t0,t0; xor t1,a0,a1;
#  and t1,t1,t0; xor a0,a1,t1)
# ---------------------------------------------------------------------------
    .globl quiz_smin
    .type quiz_smin, @function
quiz_smin:                      # a0 = the smaller of a0 and a1 (signed)
    blt     a0, a1, 1f
    mv      a0, a1
1:
    ret
    .size quiz_smin, .-quiz_smin

# ---------------------------------------------------------------------------
# clz5: two branches find the top nonzero byte; a 256-byte table gives the
# leading zeros within it (clz8), plus 0, 8, 16 or 24.
# ---------------------------------------------------------------------------
    .globl quiz_clz5
    .type quiz_clz5, @function
quiz_clz5:                      # a0 = the leading zeros of a0 (a0 != 0)
    srli    t0, a0, 16
    bnez    t0, .Lclz_hi
    srli    t0, a0, 8           # v < 2^16
    bnez    t0, .Lclz_2
.Lclz_3pc:                      # v < 2^8: 24 + clz8(v)
    auipc   t1, %pcrel_hi(quiz_clz8_table)
    add     t1, t1, a0
    lbu     a0, %pcrel_lo(.Lclz_3pc)(t1)
    addi    a0, a0, 24
    ret
.Lclz_2:                        # 16 + clz8(v >> 8)
    auipc   t1, %pcrel_hi(quiz_clz8_table)
    add     t1, t1, t0
    lbu     a0, %pcrel_lo(.Lclz_2)(t1)
    addi    a0, a0, 16
    ret
.Lclz_hi:
    srli    a0, a0, 24
    bnez    a0, .Lclz_0
.Lclz_1pc:                      # 8 + clz8(v >> 16)
    auipc   t1, %pcrel_hi(quiz_clz8_table)
    add     t1, t1, t0
    lbu     a0, %pcrel_lo(.Lclz_1pc)(t1)
    addi    a0, a0, 8
    ret
.Lclz_0:                        # clz8(v >> 24)
    auipc   t1, %pcrel_hi(quiz_clz8_table)
    add     t1, t1, a0
    lbu     a0, %pcrel_lo(.Lclz_0)(t1)
    ret
    .size quiz_clz5, .-quiz_clz5

    .section .rodata
    .type quiz_clz8_table, @object
quiz_clz8_table:                # clz8(i) = 8 - (bit length of i)
    .byte   8, 7, 6, 6, 5, 5, 5, 5, 4, 4, 4, 4, 4, 4, 4, 4
    .byte   3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3
    .byte   2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2
    .byte   2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2
    .byte   1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
    .byte   1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
    .byte   1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
    .byte   1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
    .byte   0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    .byte   0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    .byte   0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    .byte   0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    .byte   0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    .byte   0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    .byte   0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    .byte   0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    .size quiz_clz8_table, .-quiz_clz8_table