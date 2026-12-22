// SPDX-License-Identifier: MIT
// putcloop (T5 Q3): the same three-instruction loop of 64 word stores, once to
// a buffer in the RAM and once to SimCtrl PUTC (64 dots on the console):
//
//     1: sw    v, 0(a)
//        addi  n, n, -1
//        bnez  n, 1b
//
// The cycles of each loop, read from mcycle around it, are printed on perf:
// lines (they depend on the core).
//
// Class privileged: mcycle and SimCtrl, MyCPU with Zicsr only.

#include <mmio.h>
#include <stdint.h>
#include <stdio.h>

// Every program is built for every ARCH (also without Zicsr, where this one is
// never run): its CSR instructions are assembled with Zicsr enabled locally.
#define ZICSR_ON ".option push\n.option arch, +zicsr\n"
#define ZICSR_OFF "\n.option pop"

#define STORES 64

static volatile uint32_t buffer[1];

static uint32_t store_loop(uintptr_t addr, uint32_t value)
{
    uint32_t n = STORES, c0, c1;

    __asm__ volatile(ZICSR_ON
                     "    csrr  %[c0], mcycle\n"
                     "1:  sw    %[v], 0(%[a])\n"
                     "    addi  %[n], %[n], -1\n"
                     "    bnez  %[n], 1b\n"
                     "    csrr  %[c1], mcycle" ZICSR_OFF
                     : [n] "+r"(n), [c0] "=&r"(c0), [c1] "=&r"(c1)
                     : [a] "r"(addr), [v] "r"(value)
                     : "memory");
    return c1 - c0;
}

int main(void)
{
    uint32_t ram = store_loop((uintptr_t) buffer, 0x2e);
    uint32_t dev = store_loop(SIMCTRL_BASE + SIMCTRL_PUTC, '.');

    printf("\nputcloop: %d stores to the RAM and %d to PUTC\n", STORES, STORES);
    printf("perf: RAM loop %u cycles, PUTC loop %u cycles\n", (unsigned) ram,
           (unsigned) dev);
    return buffer[0] == 0x2e ? 0 : 1;
}
