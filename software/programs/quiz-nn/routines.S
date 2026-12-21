// SPDX-License-Identifier: MIT
// quiz-nn: write the routines of Problem E of the quiz here, in RV32I assembly.
// The contracts are in quiz-nn.h; the checks in main.c say what each routine
// must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// quiz_states (the array of states) is defined by main.c: use
// lui/addi with %hi(quiz_states) and %lo(quiz_states). The tables of the network
// come in through the pointer in a1 of quiz_net.

    .text

# ---------------------------------------------------------------------------
# quiz_rank: a0 = p * 1197 + o
# 1197 = 9 * 133 = 9 * (128 + 4 + 1)
#   t0 = 9p, t1 = 45p (= 9p*5), t0 = 1152p (= 9p<<7), 1152p + 45p = 1197p
# ---------------------------------------------------------------------------
    .globl quiz_rank
    .type quiz_rank, @function
quiz_rank:
    slli    t0, a0, 3           # 8p
    add     t0, t0, a0          # 9p
    slli    t1, t0, 2           # 36p
    add     t1, t1, t0          # 45p
    slli    t0, t0, 7           # 1152p
    add     a0, t0, t1          # 1197p
    add     a0, a0, a1          # + o
    ret
    .size quiz_rank, .-quiz_rank

# ---------------------------------------------------------------------------
# quiz_slot: a0 = quiz_states + 130 * i   (130i = 128i + 2i)
# ---------------------------------------------------------------------------
    .globl quiz_slot
    .type quiz_slot, @function
# Scheduled for the Stall variant: the base (lui/addi) does not depend on i,
# so it starts first and interleaves with the two shifts.
quiz_slot:
    lui     t1, %hi(quiz_states)        # 1
    slli    t0, a0, 7                   # 2  128i
    slli    a0, a0, 1                   # 3  2i
    addi    t1, t1, %lo(quiz_states)    # 4  base   (lui is 3 back)
    add     a0, a0, t0                  # 5  130i   (t0 3 back, a0 2 back)
    add     a0, a0, t1                  # 6  + base
    ret
    .size quiz_slot, .-quiz_slot

# ---------------------------------------------------------------------------
# quiz_state_copy: element dst = element src (130 bytes = 32 words + 1 half)
# dst, src even -> 130*i = 260*(i/2) is a multiple of 4, so lw/sw are aligned.
# Fully unrolled; loads are grouped before stores to avoid load-use stalls.
# ---------------------------------------------------------------------------
    .globl quiz_state_copy
    .type quiz_state_copy, @function
quiz_state_copy:
    beq     a0, a1, 9f          # same element: nothing to do
    lui     t6, %hi(quiz_states)
    addi    t6, t6, %lo(quiz_states)
    slli    t0, a0, 7
    slli    a0, a0, 1
    add     a0, a0, t0
    add     a0, a0, t6          # a0 = dst address
    slli    t0, a1, 7
    slli    a1, a1, 1
    add     a1, a1, t0
    add     a1, a1, t6          # a1 = src address

    .irp off, 0, 32, 64, 96     # 4 blocks of 8 words = 128 bytes
    lw      a2, \off+0(a1)
    lw      a3, \off+4(a1)
    lw      a4, \off+8(a1)
    lw      a5, \off+12(a1)
    lw      a6, \off+16(a1)
    lw      a7, \off+20(a1)
    lw      t0, \off+24(a1)
    lw      t1, \off+28(a1)
    sw      a2, \off+0(a0)
    sw      a3, \off+4(a0)
    sw      a4, \off+8(a0)
    sw      a5, \off+12(a0)
    sw      a6, \off+16(a0)
    sw      a7, \off+20(a0)
    sw      t0, \off+24(a0)
    sw      t1, \off+28(a0)
    .endr
    lh      t2, 128(a1)         # last 2 bytes
    sh      t2, 128(a0)
9:
    ret
    .size quiz_state_copy, .-quiz_state_copy

# ---------------------------------------------------------------------------
# HORNER r, a, b, n:  r = a * b (mod 2^32), MSB-first shift-and-add.
#   b holds an n-bit unsigned multiplier pre-shifted so its top bit is at bit 31
#   (b is destroyed). r must differ from a and b. Per bit: 2 shifts + bgez
#   (+ add when the bit is 1). No loop counter.
# ---------------------------------------------------------------------------
    .macro HORNER r, a, b, n
    srai    \r, \b, 31          # top bit: r = bit ? a : 0
    and     \r, \r, \a
    .rept \n-1
    slli    \r, \r, 1
    slli    \b, \b, 1
    bgez    \b, 88f
    add     \r, \r, \a
88:
    .endr
    .endm

# ---------------------------------------------------------------------------
# quiz_mul16: a0 = a * b (mod 2^32), b in [-4096, 4096]
# Make b >= 0 (a*b = (-a)*(-b)), then base-4 Horner, MSB first:
#   r = 4r + (bit_hi ? 2a : 0) + (bit_lo ? a : 0)
# over the bit pairs (10,9) (8,7) (6,5) (4,3) (2,1) and bit 0 alone.
# The run starts at the pair that holds the top bit of b (binary search on
# b), so a small b runs only a few steps. Special cases:
#   b < 2      -> a & -b        (0 or a)
#   b = 4096   -> a << 12
#   b >= 2048  -> bit 11 is 1: r = a, then pairs from (10,9)
# Registers: a2 = 2a, a3 = r, t0 = scratch.
# ---------------------------------------------------------------------------
    .globl quiz_mul16
    .type quiz_mul16, @function
quiz_mul16:
    bgez    a1, 1f
    sub     a0, zero, a0
    sub     a1, zero, a1
1:
    sltiu   t0, a1, 2
    bnez    t0, .Lm_01          # b = 0 or 1
    slli    a2, a0, 1           # 2a
    li      a3, 0               # r
    sltiu   t0, a1, 128
    bnez    t0, .Lm_lt128
    sltiu   t0, a1, 512
    bnez    t0, .Lm_87          # 128 <= b < 512
    srli    t0, a1, 11
    beqz    t0, .Lm_109         # 512 <= b < 2048
    srli    t0, a1, 12
    bnez    t0, .Lm_4096        # b = 4096
    mv      a3, a0              # 2048 <= b < 4096: bit 11 = 1
.Lm_109:
    slli    a3, a3, 2
    andi    t0, a1, 1 << 10
    beqz    t0, 1f
    add     a3, a3, a2
1:  andi    t0, a1, 1 << 9
    beqz    t0, .Lm_87
    add     a3, a3, a0
.Lm_87:
    slli    a3, a3, 2
    andi    t0, a1, 1 << 8
    beqz    t0, 1f
    add     a3, a3, a2
1:  andi    t0, a1, 1 << 7
    beqz    t0, .Lm_65
    add     a3, a3, a0
.Lm_65:
    slli    a3, a3, 2
    andi    t0, a1, 1 << 6
    beqz    t0, 1f
    add     a3, a3, a2
1:  andi    t0, a1, 1 << 5
    beqz    t0, .Lm_43
    add     a3, a3, a0
.Lm_43:
    slli    a3, a3, 2
    andi    t0, a1, 1 << 4
    beqz    t0, 1f
    add     a3, a3, a2
1:  andi    t0, a1, 1 << 3
    beqz    t0, .Lm_21
    add     a3, a3, a0
.Lm_21:
    slli    a3, a3, 2
    andi    t0, a1, 1 << 2
    beqz    t0, 1f
    add     a3, a3, a2
1:  andi    t0, a1, 1 << 1
    beqz    t0, .Lm_0
    add     a3, a3, a0
.Lm_0:
    slli    a3, a3, 1
    andi    t0, a1, 1
    beqz    t0, 1f
    add     a3, a3, a0
1:  mv      a0, a3
    ret

.Lm_lt128:                      # 2 <= b < 128
    sltiu   t0, a1, 8
    bnez    t0, .Lm_21          # 2 <= b < 8
    sltiu   t0, a1, 32
    bnez    t0, .Lm_43          # 8 <= b < 32
    j       .Lm_65              # 32 <= b < 128
.Lm_01:                         # b = 0 or 1: a & -b
    sub     t0, zero, a1
    and     a0, a0, t0
    ret
.Lm_4096:
    slli    a0, a0, 12
    ret
    .size quiz_mul16, .-quiz_mul16

# ---------------------------------------------------------------------------
# quiz_net: a0 = net(u), u = a0 (Q4.12, 0..4096), p = a1
#   for j in 0..7:
#     z   = (W[j]*u >> 12) + B[j]
#     t   = clamp(z + 16384, 0, 32767)
#     h   = TAB[t>>10] + ((TAB[(t>>10)+1] - TAB[t>>10]) * (t & 1023) >> 10)
#     acc += V[j]*h
#   return (acc >> 12) + B2
# Layout: W at 0, B at 16, V at 32, B2 at 48, TAB at 50 (bytes)
# Leaf: the three products are inlined (HORNER), so no call, no stack,
# no s register is touched.
#   a1 = &W[j], a6 = end of W, a7 = &TAB[0], a5 = acc, t6 = u << 19
# ---------------------------------------------------------------------------
    .globl quiz_net
    .type quiz_net, @function
quiz_net:
    addi    a7, a1, 50          # &TAB[0]
    addi    a6, a1, 16          # end of W
    li      a5, 0               # acc
    slli    t6, a0, 19          # u (0..4096, 13 bits): bit 12 -> bit 31

.Lnet_loop:
    # z = (W[j] * u >> 12) + B[j]          (u >= 0: 13-bit multiplier)
    lh      a2, 0(a1)
    mv      a3, t6
    HORNER  a4, a2, a3, 13
    srai    a4, a4, 12
    lh      t0, 16(a1)
    add     a4, a4, t0

    # t = clamp(z + 16384, 0, 32767)
    li      t1, 16384
    add     a4, a4, t1
    bltz    a4, .Lnet_low       # t < 0 -> TAB[0] (idx 0, frac 0)
    li      t1, 32767
    bge     t1, a4, 1f
    mv      a4, t1              # t > 32767 -> idx 31, frac 1023
1:
    srai    t2, a4, 10          # idx (0..31)
    slli    t2, t2, 1
    add     t2, t2, a7
    lh      t3, 0(t2)           # TAB[idx]
    lh      t4, 2(t2)           # TAB[idx+1]
    sub     t4, t4, t3          # diff
    andi    a3, a4, 1023        # frac (10 bits, >= 0)
    slli    a3, a3, 22          # bit 9 -> bit 31
    HORNER  t5, t4, a3, 10      # diff * frac
    srai    t5, t5, 10
    add     a3, t5, t3          # h
    j       .Lnet_h
.Lnet_low:
    lh      a3, 0(a7)           # TAB[0]
.Lnet_h:
    # acc += V[j] * h                      (h in [-4096, 4096])
    lh      a2, 32(a1)
    bgez    a3, 2f
    sub     a3, zero, a3        # h -> -h, V -> -V
    sub     a2, zero, a2
2:
    slli    a3, a3, 19          # bit 12 -> bit 31
    HORNER  a4, a2, a3, 13
    add     a5, a5, a4

    addi    a1, a1, 2
    bne     a1, a6, .Lnet_loop

    srai    a0, a5, 12
    lh      t0, -2(a7)          # B2
    add     a0, a0, t0
    ret
    .size quiz_net, .-quiz_net

# ---------------------------------------------------------------------------
# quiz_dfs: dfs(0, x) = x; dfs(n, x) = dfs(n-1, x) + (x ^ n)
# One call per level; each level keeps ra in its own 16-byte frame.
# Local convention, every level returns (a1 = x is never written):
#   a0 = dfs(n, x)
#   a2 = n + 1            (= the caller's n)
#   a3 = x ^ (n + 1)      (= the caller's term, computed one level early)
# so the caller only does add a0, a0, a3 and prepares a2/a3 for its own caller.
# Scheduled for the Stall variant (no forwarding): no instruction reads a
# register written by the instruction just before it (or two before it).
# ---------------------------------------------------------------------------
    .globl quiz_dfs
    .type quiz_dfs, @function
quiz_dfs:
    beqz    a0, .Ldfs_base      # rare: last level (common path falls through)
    addi    a0, a0, -1          # early: next level's beqz is 3+ instrs away
    sw      ra, -4(sp)          # = 12(new sp); uses old sp, no wait on addi sp
    addi    sp, sp, -16
    jal     ra, quiz_dfs        # a0 = dfs(n-1), a2 = n, a3 = x ^ n
    lw      ra, 12(sp)          # load first; ret is 4 instrs later
    addi    a2, a2, 1           # n + 1 for our caller
    add     a0, a0, a3          # dfs(n-1) + (x ^ n)
    addi    sp, sp, 16
    xor     a3, a2, a1          # x ^ (n + 1) for our caller (a2 is 2 back)
    ret
.Ldfs_base:                     # n = 0: dfs = x, hand back 1 and x ^ 1
    li      a2, 1
    mv      a0, a1
    xori    a3, a1, 1
    ret
    .size quiz_dfs, .-quiz_dfs