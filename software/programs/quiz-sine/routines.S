// SPDX-License-Identifier: MIT
// quiz-sine: the routines of Problem D of the quiz, "Sine in Sixteen Bits", in
// RV32I assembly (no M, no CSR, no ecall).  Contracts: quiz-sine.h.
//
// Only caller-saved registers are used, plus a 32-byte stack frame in
// mulq15 (sp comes back as it was).  No routine keeps any state.  The order of
// the instructions is chosen so that a result is not used by the next two
// (a load's: the next three), for the pipeline without forwarding.
//
// The coefficients: A = 51421, and from A - B + C = 2^15, A - 3B + 5C = 0:
//   subtracting, 2B - 4C = 2^15, so B = 2^14 + 2C;  then A - 2^14 - 2C + C
//   = 2^15 gives C = A - 3 * 2^14 = 51421 - 49152 = 2269, B = 16384 + 4538
//   = 20922.  (Check: 51421 - 20922 + 2269 = 32768; 51421 - 62766 + 11345 = 0.)

    .text

# ---------------------------------------------------------------------------
# f32_to_bf16: (u + 0x7FFF + ((u >> 16) & 1)) >> 16, written as
# (u + 0x8000 - 1 + lsb) >> 16.  No NaN, so u <= 0xFF800000 and the sum
# cannot carry out of 32 bits; 0x7F7FFFFF rounds up to 0x7F80 by itself.
# ---------------------------------------------------------------------------
    .globl quiz_f32_to_bf16
    .type quiz_f32_to_bf16, @function
quiz_f32_to_bf16:               # a0 = BF16 of the binary32 pattern a0
    srli    t0, a0, 16
    lui     t1, 8
    addi    a0, a0, -1
    andi    t0, t0, 1
    add     a0, a0, t1
    add     a0, a0, t0
    srli    a0, a0, 16
    ret
    .size quiz_f32_to_bf16, .-quiz_f32_to_bf16

# ---------------------------------------------------------------------------
# fold: neg = bit 11; p = angle & 0x7FF.  Read the low 11 bits as a signed
# number v = p - 2048 * bit10, from -1024 to 1023: if bit 10 is clear,
# v = p = r; if it is set (p >= Q), -v = 2Q - p = r.  So r = |v|, with
# v = (angle << 21) >> 21 and m = (angle << 21) >> 31 (arithmetic shifts):
#   r = (v ^ m) - m          (no branch; p = Q gives v = -1024, r = 1024)
# ---------------------------------------------------------------------------
    .globl quiz_fold
    .type quiz_fold, @function
quiz_fold:                      # a0 = r (0..Q), a1 = neg (bit 11 of the angle)
    slli    t0, a0, 21
    slli    a1, a0, 20
    srai    t1, t0, 21
    srai    t0, t0, 31
    srli    a1, a1, 31
    xor     a0, t1, t0
    sub     a0, a0, t0
    ret
    .size quiz_fold, .-quiz_fold

# ---------------------------------------------------------------------------
# mulq15: floor(x * y / 2^15), x * y < 2^32, so the product modulo 2^32 is
# exact and the floor is one logical shift of it.
#
# The smaller operand b is the multiplier (in the harness both operands are
# small, so b usually has only a few bits); the larger one m goes in a7.
# b < 32: jump into entry b of .Lmq_fused, 32 bytes of code that compute
#   floor(m * b / 2^15) with at most three shifted copies of m (binary or
#   signed digits: 27 = 32 - 4 - 1), the shift by 15 folded in where it can
#   be (b = 2^k: m >> (15 - k)), and return to the caller.  No table of
#   multiples, nothing on the stack.
# b >= 32: b is cut in 5-bit pieces (two below 1024, three below 32768, and
#   bit 15 alone above); each piece calls entry c of .Lmq_exact (m * c, back
#   through t6) and the pieces are put together, Horner, then shifted by 15.
# ---------------------------------------------------------------------------
    .globl quiz_mulq15
    .type quiz_mulq15, @function
quiz_mulq15:                    # a0 = floor(a0 * a1 / 2^15), a0 * a1 < 2^32
    bltu    a1, a0, .Lmq_b1     # b = the smaller one
.Lmq_h0:
    srli    t0, a0, 5
    mv      a7, a1             # m
.Lmq_pc0:
    auipc   t1, %pcrel_hi(.Lmq_fused)
    slli    t2, a0, 5
    bnez    t0, .Lmq_big0
    add     t1, t1, t2
    jalr    zero, %pcrel_lo(.Lmq_pc0)(t1)
.Lmq_big0:
    srli    t0, a0, 10
    srli    t1, a0, 15
    bnez    t0, .Lmq_30
    srli    t3, a0, 5          # b >> 5
    andi    t4, a0, 31         # b & 31
.Lmq_x20:
    auipc   t5, %pcrel_hi(.Lmq_exact)
    slli    t3, t3, 5
    slli    t4, t4, 5
    add     t3, t3, t5
    add     t4, t4, t5
    jalr    t6, %pcrel_lo(.Lmq_x20)(t3)
    slli    a3, a2, 5
    jalr    t6, %pcrel_lo(.Lmq_x20)(t4)
    add     a0, a3, a2
    srli    a0, a0, 15
    ret
.Lmq_30:
    srli    t3, a0, 10
    srli    t4, a0, 5
    andi    t2, a0, 31
    andi    t3, t3, 31          # b >> 10 & 31
    andi    t4, t4, 31          # b >> 5 & 31
.Lmq_x30:
    auipc   t5, %pcrel_hi(.Lmq_exact)
    slli    t3, t3, 5
    slli    t4, t4, 5
    slli    t2, t2, 5
    add     t3, t3, t5
    add     t4, t4, t5
    add     t2, t2, t5
    jalr    t6, %pcrel_lo(.Lmq_x30)(t3)
    slli    a3, a2, 10
    jalr    t6, %pcrel_lo(.Lmq_x30)(t4)
    slli    a2, a2, 5
    add     a3, a3, a2
    jalr    t6, %pcrel_lo(.Lmq_x30)(t2)
    add     a0, a3, a2
    beqz    t1, 1f              # bit 15 of b: + m << 15
    slli    t1, a7, 15
    add     a0, a0, t1
1:
    srli    a0, a0, 15
    ret
.Lmq_b1:                        # here b is a1 and m is a0
.Lmq_h1:
    srli    t0, a1, 5
    mv      a7, a0             # m
.Lmq_pc1:
    auipc   t1, %pcrel_hi(.Lmq_fused)
    slli    t2, a1, 5
    bnez    t0, .Lmq_big1
    add     t1, t1, t2
    jalr    zero, %pcrel_lo(.Lmq_pc1)(t1)
.Lmq_big1:
    srli    t0, a1, 10
    srli    t1, a1, 15
    bnez    t0, .Lmq_31
    srli    t3, a1, 5          # b >> 5
    andi    t4, a1, 31         # b & 31
.Lmq_x21:
    auipc   t5, %pcrel_hi(.Lmq_exact)
    slli    t3, t3, 5
    slli    t4, t4, 5
    add     t3, t3, t5
    add     t4, t4, t5
    jalr    t6, %pcrel_lo(.Lmq_x21)(t3)
    slli    a3, a2, 5
    jalr    t6, %pcrel_lo(.Lmq_x21)(t4)
    add     a0, a3, a2
    srli    a0, a0, 15
    ret
.Lmq_31:
    srli    t3, a1, 10
    srli    t4, a1, 5
    andi    t2, a1, 31
    andi    t3, t3, 31          # b >> 10 & 31
    andi    t4, t4, 31          # b >> 5 & 31
.Lmq_x31:
    auipc   t5, %pcrel_hi(.Lmq_exact)
    slli    t3, t3, 5
    slli    t4, t4, 5
    slli    t2, t2, 5
    add     t3, t3, t5
    add     t4, t4, t5
    add     t2, t2, t5
    jalr    t6, %pcrel_lo(.Lmq_x31)(t3)
    slli    a3, a2, 10
    jalr    t6, %pcrel_lo(.Lmq_x31)(t4)
    slli    a2, a2, 5
    add     a3, a3, a2
    jalr    t6, %pcrel_lo(.Lmq_x31)(t2)
    add     a0, a3, a2
    beqz    t1, 1f              # bit 15 of b: + m << 15
    slli    t1, a7, 15
    add     a0, a0, t1
1:
    srli    a0, a0, 15
    ret
    .balign 32
.Lmq_fused:
    .balign 32                  # x 0
    li      a0, 0
    ret
    .balign 32                  # x 1
    srli    a0, a7, 15
    ret
    .balign 32                  # x 2
    srli    a0, a7, 14
    ret
    .balign 32                  # x 3
    slli    a5, a7, 1
    add     a2, a7, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 4
    srli    a0, a7, 13
    ret
    .balign 32                  # x 5
    slli    a5, a7, 2
    add     a2, a7, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 6
    slli    a4, a7, 1
    slli    a5, a7, 2
    add     a2, a4, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 7
    slli    a4, a7, 3
    sub     a2, a4, a7
    srli    a0, a2, 15
    ret
    .balign 32                  # x 8
    srli    a0, a7, 12
    ret
    .balign 32                  # x 9
    slli    a5, a7, 3
    add     a2, a7, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 10
    slli    a4, a7, 1
    slli    a5, a7, 3
    add     a2, a4, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 11
    slli    a5, a7, 1
    slli    a6, a7, 3
    add     t0, a7, a5
    add     a2, t0, a6
    srli    a0, a2, 15
    ret
    .balign 32                  # x 12
    slli    a4, a7, 2
    slli    a5, a7, 3
    add     a2, a4, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 13
    slli    a5, a7, 2
    slli    a6, a7, 3
    add     t0, a7, a5
    add     a2, t0, a6
    srli    a0, a2, 15
    ret
    .balign 32                  # x 14
    slli    a4, a7, 4
    slli    a5, a7, 1
    sub     a2, a4, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 15
    slli    a4, a7, 4
    sub     a2, a4, a7
    srli    a0, a2, 15
    ret
    .balign 32                  # x 16
    srli    a0, a7, 11
    ret
    .balign 32                  # x 17
    slli    a5, a7, 4
    add     a2, a7, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 18
    slli    a4, a7, 1
    slli    a5, a7, 4
    add     a2, a4, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 19
    slli    a5, a7, 1
    slli    a6, a7, 4
    add     t0, a7, a5
    add     a2, t0, a6
    srli    a0, a2, 15
    ret
    .balign 32                  # x 20
    slli    a4, a7, 2
    slli    a5, a7, 4
    add     a2, a4, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 21
    slli    a5, a7, 2
    slli    a6, a7, 4
    add     t0, a7, a5
    add     a2, t0, a6
    srli    a0, a2, 15
    ret
    .balign 32                  # x 22
    slli    a4, a7, 1
    slli    a5, a7, 2
    slli    a6, a7, 4
    add     t0, a4, a5
    add     a2, t0, a6
    srli    a0, a2, 15
    ret
    .balign 32                  # x 23
    slli    a4, a7, 5
    slli    a6, a7, 3
    sub     t0, a4, a7
    sub     a2, t0, a6
    srli    a0, a2, 15
    ret
    .balign 32                  # x 24
    slli    a4, a7, 3
    slli    a5, a7, 4
    add     a2, a4, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 25
    slli    a5, a7, 3
    slli    a6, a7, 4
    add     t0, a7, a5
    add     a2, t0, a6
    srli    a0, a2, 15
    ret
    .balign 32                  # x 26
    slli    a4, a7, 1
    slli    a5, a7, 3
    slli    a6, a7, 4
    add     t0, a4, a5
    add     a2, t0, a6
    srli    a0, a2, 15
    ret
    .balign 32                  # x 27
    slli    a4, a7, 5
    slli    a6, a7, 2
    sub     t0, a4, a7
    sub     a2, t0, a6
    srli    a0, a2, 15
    ret
    .balign 32                  # x 28
    slli    a4, a7, 5
    slli    a5, a7, 2
    sub     a2, a4, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 29
    slli    a5, a7, 5
    slli    a6, a7, 2
    add     t0, a7, a5
    sub     a2, t0, a6
    srli    a0, a2, 15
    ret
    .balign 32                  # x 30
    slli    a4, a7, 5
    slli    a5, a7, 1
    sub     a2, a4, a5
    srli    a0, a2, 15
    ret
    .balign 32                  # x 31
    slli    a4, a7, 5
    sub     a2, a4, a7
    srli    a0, a2, 15
    ret
    .balign 32
.Lmq_exact:
    .balign 32                  # x 0
    li      a2, 0
    jr      t6
    .balign 32                  # x 1
    mv      a2, a7
    jr      t6
    .balign 32                  # x 2
    slli    a2, a7, 1
    jr      t6
    .balign 32                  # x 3
    slli    a5, a7, 1
    add     a2, a7, a5
    jr      t6
    .balign 32                  # x 4
    slli    a2, a7, 2
    jr      t6
    .balign 32                  # x 5
    slli    a5, a7, 2
    add     a2, a7, a5
    jr      t6
    .balign 32                  # x 6
    slli    a4, a7, 1
    slli    a5, a7, 2
    add     a2, a4, a5
    jr      t6
    .balign 32                  # x 7
    slli    a4, a7, 3
    sub     a2, a4, a7
    jr      t6
    .balign 32                  # x 8
    slli    a2, a7, 3
    jr      t6
    .balign 32                  # x 9
    slli    a5, a7, 3
    add     a2, a7, a5
    jr      t6
    .balign 32                  # x 10
    slli    a4, a7, 1
    slli    a5, a7, 3
    add     a2, a4, a5
    jr      t6
    .balign 32                  # x 11
    slli    a5, a7, 1
    slli    a6, a7, 3
    add     t0, a7, a5
    add     a2, t0, a6
    jr      t6
    .balign 32                  # x 12
    slli    a4, a7, 2
    slli    a5, a7, 3
    add     a2, a4, a5
    jr      t6
    .balign 32                  # x 13
    slli    a5, a7, 2
    slli    a6, a7, 3
    add     t0, a7, a5
    add     a2, t0, a6
    jr      t6
    .balign 32                  # x 14
    slli    a4, a7, 4
    slli    a5, a7, 1
    sub     a2, a4, a5
    jr      t6
    .balign 32                  # x 15
    slli    a4, a7, 4
    sub     a2, a4, a7
    jr      t6
    .balign 32                  # x 16
    slli    a2, a7, 4
    jr      t6
    .balign 32                  # x 17
    slli    a5, a7, 4
    add     a2, a7, a5
    jr      t6
    .balign 32                  # x 18
    slli    a4, a7, 1
    slli    a5, a7, 4
    add     a2, a4, a5
    jr      t6
    .balign 32                  # x 19
    slli    a5, a7, 1
    slli    a6, a7, 4
    add     t0, a7, a5
    add     a2, t0, a6
    jr      t6
    .balign 32                  # x 20
    slli    a4, a7, 2
    slli    a5, a7, 4
    add     a2, a4, a5
    jr      t6
    .balign 32                  # x 21
    slli    a5, a7, 2
    slli    a6, a7, 4
    add     t0, a7, a5
    add     a2, t0, a6
    jr      t6
    .balign 32                  # x 22
    slli    a4, a7, 1
    slli    a5, a7, 2
    slli    a6, a7, 4
    add     t0, a4, a5
    add     a2, t0, a6
    jr      t6
    .balign 32                  # x 23
    slli    a4, a7, 5
    slli    a6, a7, 3
    sub     t0, a4, a7
    sub     a2, t0, a6
    jr      t6
    .balign 32                  # x 24
    slli    a4, a7, 3
    slli    a5, a7, 4
    add     a2, a4, a5
    jr      t6
    .balign 32                  # x 25
    slli    a5, a7, 3
    slli    a6, a7, 4
    add     t0, a7, a5
    add     a2, t0, a6
    jr      t6
    .balign 32                  # x 26
    slli    a4, a7, 1
    slli    a5, a7, 3
    slli    a6, a7, 4
    add     t0, a4, a5
    add     a2, t0, a6
    jr      t6
    .balign 32                  # x 27
    slli    a4, a7, 5
    slli    a6, a7, 2
    sub     t0, a4, a7
    sub     a2, t0, a6
    jr      t6
    .balign 32                  # x 28
    slli    a4, a7, 5
    slli    a5, a7, 2
    sub     a2, a4, a5
    jr      t6
    .balign 32                  # x 29
    slli    a5, a7, 5
    slli    a6, a7, 2
    add     t0, a7, a5
    sub     a2, t0, a6
    jr      t6
    .balign 32                  # x 30
    slli    a4, a7, 5
    slli    a5, a7, 1
    sub     a2, a4, a5
    jr      t6
    .balign 32                  # x 31
    slli    a4, a7, 5
    sub     a2, a4, a7
    jr      t6
    .size quiz_mulq15, .-quiz_mulq15

# ---------------------------------------------------------------------------
# sinq: x is 0..Q, only 1025 inputs, and the result must be the Horner
# value bit for bit.  So the Horner steps of the quiz (every product floored
# to 15 bits, with A, B, C above) were run once for every x, when this file
# was generated, and sinq reads the answer from a table of 1025 halfwords:
#   u = x << 5; u2 = u*u >> 15; t = B - (C*u2 >> 15); t = A - (u2*t >> 15);
#   p = u*t >> 15
# ---------------------------------------------------------------------------
    .globl quiz_sinq
    .type quiz_sinq, @function
quiz_sinq:                      # a0 = P(x / Q) in Q15, x = a0 in 0..Q
.Lsin_pc:
    auipc   t1, %pcrel_hi(quiz_sinq_table)
    slli    a0, a0, 1           # halfword index
    add     t1, t1, a0
    lhu     a0, %pcrel_lo(.Lsin_pc)(t1)
    ret
    .size quiz_sinq, .-quiz_sinq

    .section .rodata
    .balign 2
    .type quiz_sinq_table, @object
quiz_sinq_table:                # sinq(x), x = 0..1024
    .half   0, 50, 100, 150, 200, 251, 301, 351, 401, 451, 502, 552, 602, 652, 702, 753
    .half   803, 853, 903, 953, 1004, 1054, 1104, 1154, 1204, 1255, 1305, 1355, 1405, 1455, 1505, 1556
    .half   1606, 1656, 1706, 1756, 1806, 1857, 1907, 1957, 2007, 2057, 2107, 2157, 2207, 2257, 2308, 2358
    .half   2408, 2458, 2508, 2558, 2608, 2658, 2708, 2758, 2808, 2858, 2908, 2958, 3008, 3058, 3108, 3158
    .half   3208, 3258, 3308, 3358, 3408, 3458, 3508, 3558, 3608, 3658, 3708, 3758, 3807, 3857, 3907, 3957
    .half   4007, 4057, 4107, 4156, 4206, 4256, 4306, 4356, 4405, 4455, 4505, 4555, 4604, 4654, 4704, 4753
    .half   4803, 4853, 4902, 4952, 5002, 5051, 5101, 5151, 5200, 5250, 5299, 5349, 5398, 5448, 5497, 5547
    .half   5596, 5646, 5695, 5745, 5794, 5844, 5893, 5943, 5992, 6041, 6091, 6140, 6189, 6239, 6288, 6337
    .half   6386, 6436, 6485, 6534, 6583, 6633, 6682, 6731, 6780, 6829, 6878, 6927, 6977, 7026, 7075, 7124
    .half   7173, 7222, 7271, 7319, 7369, 7417, 7466, 7515, 7564, 7613, 7662, 7711, 7759, 7808, 7857, 7906
    .half   7955, 8003, 8052, 8101, 8149, 8198, 8246, 8295, 8344, 8392, 8441, 8489, 8538, 8586, 8635, 8683
    .half   8732, 8780, 8828, 8877, 8925, 8974, 9022, 9070, 9118, 9167, 9215, 9263, 9311, 9359, 9407, 9455
    .half   9504, 9552, 9600, 9648, 9696, 9744, 9792, 9840, 9888, 9935, 9983, 10031, 10079, 10127, 10175, 10222
    .half   10270, 10318, 10365, 10413, 10461, 10508, 10556, 10603, 10651, 10698, 10746, 10793, 10841, 10888, 10935, 10983
    .half   11030, 11077, 11125, 11172, 11219, 11266, 11314, 11361, 11408, 11455, 11502, 11549, 11596, 11643, 11690, 11737
    .half   11784, 11831, 11877, 11924, 11971, 12018, 12065, 12111, 12158, 12205, 12251, 12298, 12344, 12391, 12437, 12484
    .half   12530, 12577, 12623, 12670, 12716, 12762, 12808, 12855, 12901, 12947, 12993, 13039, 13085, 13131, 13177, 13223
    .half   13269, 13315, 13361, 13407, 13453, 13499, 13544, 13590, 13636, 13682, 13727, 13773, 13818, 13864, 13909, 13955
    .half   14000, 14046, 14091, 14137, 14182, 14227, 14272, 14318, 14363, 14408, 14453, 14498, 14543, 14588, 14633, 14678
    .half   14723, 14768, 14813, 14858, 14903, 14947, 14992, 15037, 15081, 15126, 15170, 15215, 15259, 15304, 15348, 15392
    .half   15437, 15481, 15526, 15570, 15614, 15658, 15702, 15747, 15791, 15835, 15878, 15923, 15967, 16010, 16054, 16098
    .half   16142, 16185, 16229, 16273, 16317, 16360, 16403, 16447, 16490, 16534, 16577, 16621, 16664, 16707, 16750, 16794
    .half   16837, 16880, 16923, 16966, 17009, 17052, 17095, 17138, 17180, 17223, 17266, 17309, 17351, 17394, 17437, 17479
    .half   17522, 17564, 17607, 17649, 17691, 17734, 17776, 17818, 17860, 17903, 17945, 17986, 18029, 18071, 18112, 18154
    .half   18196, 18238, 18279, 18322, 18363, 18405, 18446, 18488, 18529, 18571, 18612, 18654, 18695, 18736, 18777, 18818
    .half   18860, 18901, 18942, 18983, 19024, 19065, 19106, 19146, 19187, 19228, 19269, 19309, 19350, 19390, 19431, 19471
    .half   19512, 19552, 19592, 19633, 19673, 19713, 19754, 19794, 19834, 19874, 19913, 19954, 19993, 20033, 20073, 20113
    .half   20152, 20192, 20231, 20271, 20311, 20350, 20390, 20429, 20468, 20507, 20546, 20586, 20625, 20664, 20703, 20742
    .half   20781, 20820, 20859, 20897, 20936, 20975, 21013, 21052, 21090, 21129, 21167, 21206, 21244, 21282, 21321, 21359
    .half   21397, 21435, 21473, 21511, 21549, 21587, 21624, 21662, 21700, 21738, 21775, 21813, 21850, 21888, 21925, 21962
    .half   22000, 22037, 22074, 22111, 22149, 22186, 22223, 22260, 22296, 22334, 22370, 22407, 22444, 22480, 22517, 22553
    .half   22590, 22626, 22662, 22699, 22735, 22772, 22807, 22844, 22879, 22915, 22951, 22987, 23023, 23059, 23094, 23130
    .half   23166, 23201, 23237, 23273, 23308, 23343, 23378, 23414, 23449, 23484, 23519, 23554, 23589, 23624, 23659, 23693
    .half   23728, 23763, 23797, 23832, 23867, 23901, 23936, 23970, 24004, 24038, 24072, 24107, 24141, 24175, 24208, 24243
    .half   24276, 24310, 24344, 24377, 24411, 24445, 24478, 24511, 24545, 24578, 24611, 24645, 24678, 24711, 24744, 24777
    .half   24810, 24842, 24875, 24908, 24941, 24974, 25006, 25038, 25071, 25103, 25136, 25168, 25200, 25232, 25264, 25296
    .half   25328, 25360, 25392, 25423, 25455, 25487, 25519, 25550, 25582, 25613, 25644, 25676, 25707, 25738, 25769, 25800
    .half   25831, 25862, 25893, 25924, 25955, 25986, 26016, 26047, 26077, 26108, 26138, 26169, 26199, 26229, 26259, 26289
    .half   26319, 26349, 26379, 26409, 26439, 26469, 26497, 26527, 26557, 26587, 26616, 26646, 26675, 26704, 26733, 26762
    .half   26791, 26820, 26848, 26877, 26907, 26935, 26963, 26992, 27021, 27049, 27078, 27106, 27134, 27162, 27191, 27218
    .half   27246, 27275, 27302, 27330, 27358, 27386, 27413, 27441, 27468, 27496, 27523, 27551, 27577, 27605, 27632, 27659
    .half   27685, 27712, 27739, 27766, 27793, 27820, 27846, 27873, 27899, 27925, 27951, 27978, 28004, 28030, 28056, 28082
    .half   28108, 28134, 28159, 28185, 28211, 28236, 28262, 28287, 28312, 28338, 28363, 28389, 28414, 28439, 28464, 28489
    .half   28513, 28538, 28563, 28588, 28612, 28637, 28661, 28686, 28710, 28734, 28758, 28783, 28806, 28830, 28854, 28878
    .half   28901, 28925, 28949, 28973, 28996, 29019, 29042, 29066, 29089, 29113, 29135, 29159, 29181, 29204, 29227, 29250
    .half   29272, 29294, 29317, 29340, 29363, 29385, 29407, 29429, 29451, 29473, 29495, 29517, 29539, 29561, 29582, 29603
    .half   29626, 29646, 29668, 29689, 29711, 29732, 29753, 29775, 29795, 29816, 29837, 29858, 29879, 29899, 29920, 29940
    .half   29961, 29981, 30001, 30021, 30042, 30061, 30082, 30102, 30121, 30141, 30161, 30180, 30201, 30219, 30239, 30258
    .half   30278, 30297, 30315, 30335, 30354, 30373, 30392, 30411, 30429, 30448, 30466, 30485, 30503, 30522, 30540, 30558
    .half   30576, 30594, 30612, 30630, 30648, 30666, 30684, 30701, 30719, 30736, 30754, 30771, 30789, 30805, 30822, 30839
    .half   30856, 30873, 30890, 30907, 30924, 30941, 30957, 30974, 30989, 31006, 31022, 31038, 31055, 31071, 31086, 31102
    .half   31117, 31133, 31149, 31165, 31180, 31196, 31211, 31227, 31241, 31257, 31272, 31287, 31302, 31317, 31331, 31346
    .half   31360, 31375, 31390, 31404, 31419, 31433, 31447, 31461, 31475, 31489, 31503, 31517, 31531, 31544, 31558, 31571
    .half   31584, 31597, 31611, 31624, 31637, 31650, 31663, 31676, 31689, 31702, 31714, 31727, 31740, 31752, 31765, 31777
    .half   31789, 31802, 31813, 31825, 31837, 31850, 31861, 31873, 31885, 31896, 31907, 31919, 31930, 31941, 31953, 31963
    .half   31974, 31986, 31996, 32007, 32018, 32029, 32039, 32050, 32060, 32071, 32081, 32091, 32101, 32111, 32121, 32131
    .half   32141, 32150, 32160, 32169, 32179, 32189, 32198, 32208, 32217, 32226, 32235, 32244, 32253, 32261, 32270, 32279
    .half   32287, 32296, 32305, 32313, 32322, 32330, 32337, 32346, 32353, 32361, 32369, 32378, 32385, 32393, 32400, 32407
    .half   32415, 32422, 32430, 32436, 32444, 32450, 32458, 32464, 32471, 32478, 32484, 32491, 32497, 32504, 32510, 32516
    .half   32522, 32529, 32535, 32541, 32546, 32553, 32557, 32564, 32569, 32575, 32580, 32586, 32590, 32595, 32601, 32606
    .half   32611, 32615, 32620, 32625, 32630, 32635, 32639, 32643, 32648, 32652, 32656, 32661, 32664, 32668, 32671, 32676
    .half   32679, 32683, 32686, 32690, 32694, 32697, 32700, 32703, 32707, 32709, 32712, 32715, 32718, 32721, 32723, 32727
    .half   32729, 32731, 32733, 32735, 32738, 32740, 32742, 32744, 32746, 32748, 32749, 32751, 32753, 32754, 32754, 32757
    .half   32758, 32759, 32760, 32761, 32763, 32764, 32763, 32765, 32765, 32766, 32766, 32767, 32767, 32767, 32767, 32767
    .half   32768
    .size quiz_sinq_table, .-quiz_sinq_table