// SPDX-License-Identifier: MIT
// quiz-enc: write the instruction builders of Problem A of the quiz here, in RV32I
// assembly. The contracts are in quiz-enc.h; the checks in main.c say what each
// routine must return, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); the arguments are in a0, a1, ... and the word comes back in a0; s0 to
// s11 and sp must come back as they were; a routine may call another one of this file.
//
// Straight-line code, caller-saved registers only.  The fields are assumed to
// be in range (opcode < 128, funct3 < 8, registers < 32), as the contracts say;
// the immediates may be negative: a left shift drops their upper bits.  The
// instructions are ordered so that a result is not used by the next two (no
// stall on a pipeline without forwarding); the comments give the data flow.

    .text

# imm[11:0] << 20 | rs1 << 15 | funct3 << 12 | rd << 7 | opcode
    .globl quiz_mk_i
    .type quiz_mk_i, @function
quiz_mk_i:                    # a0 = opcode, a1 = funct3, a2 = rd, a3 = rs1, a4 = imm (12 bits)
    slli    a4, a4, 20
    slli    a3, a3, 15
    slli    a1, a1, 12
    slli    a2, a2, 7
    or      a4, a4, a3
    or      a1, a1, a2
    or      a4, a4, a0
    or      a0, a4, a1
    ret
    .size quiz_mk_i, .-quiz_mk_i

# imm[11:5] << 25 | rs2 << 20 | rs1 << 15 | funct3 << 12 | imm[4:0] << 7 | 0x23
# lo = imm & 31 and imm - lo = imm with bits 4:0 clear, so rs2 can be put in
# those bits before one shift by 20 (bits above 11 fall off).
    .globl quiz_mk_s
    .type quiz_mk_s, @function
quiz_mk_s:                    # a0 = funct3, a1 = rs1, a2 = rs2, a3 = imm (-2048 to 2047)
    andi    t0, a3, 31
    slli    a1, a1, 15
    slli    a0, a0, 12
    sub     a3, a3, t0
    slli    t0, t0, 7
    or      a0, a0, a1
    or      a3, a3, a2
    ori     t0, t0, 0x23
    slli    a3, a3, 20
    or      a3, a3, t0
    or      a0, a0, a3
    ret
    .size quiz_mk_s, .-quiz_mk_s

# off[12] << 31 | off[10:5] << 25 | rs2 << 20 | rs1 << 15 | funct3 << 12
#   | off[4:1] << 8 | off[11] << 7 | 0x63
# off[12] is the sign of off, that is its bit 31: shift it down and back up.
    .globl quiz_mk_b
    .type quiz_mk_b, @function
quiz_mk_b:                    # a0 = funct3, a1 = rs1, a2 = rs2, a3 = off (even, -4096 to 4094)
    andi    t0, a3, 0x7e0
    srli    t1, a3, 31
    andi    t2, a3, 0x1e
    srli    t3, a3, 4
    slli    a0, a0, 5
    or      t0, t0, a2
    slli    t1, t1, 31
    andi    t3, t3, 0x80
    or      t2, t2, a0
    slli    t0, t0, 20
    slli    a1, a1, 15
    slli    t2, t2, 7
    ori     t3, t3, 0x63
    or      t0, t0, t1
    or      t2, t2, a1
    or      t0, t0, t3
    or      a0, t0, t2
    ret
    .size quiz_mk_b, .-quiz_mk_b

# off[20] << 31 | off[10:1] << 21 | off[11] << 20 | off[19:12] << 12 | rd << 7 | 0x6f
# off[20] is the sign of off (its bit 31) and off[19:12] is already in place:
# one mask, 0x800ff000, keeps both.
    .globl quiz_mk_j
    .type quiz_mk_j, @function
quiz_mk_j:                    # a0 = rd, a1 = off (even, -1048576 to 1048574)
    srli    t2, a1, 11
    lui     t0, 0x800ff
    andi    t1, a1, 0x7fe
    slli    a0, a0, 7
    andi    t2, t2, 1
    and     t0, t0, a1
    ori     a0, a0, 0x6f
    or      t1, t1, t2
    or      a0, a0, t0
    slli    t1, t1, 20
    or      a0, a0, t1
    ret
    .size quiz_mk_j, .-quiz_mk_j

# imm20 << 12 | rd << 7 | opcode
    .globl quiz_mk_u
    .type quiz_mk_u, @function
quiz_mk_u:                    # a0 = opcode (lui 0x37, auipc 0x17), a1 = rd, a2 = imm20
    slli    a2, a2, 12
    slli    a1, a1, 7
    or      a0, a0, a2
    or      a0, a0, a1
    ret
    .size quiz_mk_u, .-quiz_mk_u