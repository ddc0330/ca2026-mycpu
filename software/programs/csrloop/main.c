// SPDX-License-Identifier: MIT
// csrloop (T4 Q3): a loop that reads mcycle with csrr in every iteration, and
// an instruction right behind it that uses the value read: the difference of
// two reads is the cycles of one iteration, which the program prints on a
// perf: line (it depends on the variant).
//
//     1: addi  n, n, -1
//        csrr  now, mcycle
//        sub   delta, now, prev      reads the csrr's result
//        mv    prev, now
//        bnez  n, 1b
//
// Class privileged: mcycle is a machine-mode CSR, MyCPU with Zicsr only.

#include <stdint.h>
#include <stdio.h>

// Every program is built for every ARCH (also without Zicsr, where this one is
// never run): its CSR instructions are assembled with Zicsr enabled locally.
#define ZICSR_ON ".option push\n.option arch, +zicsr\n"
#define ZICSR_OFF "\n.option pop"

int main(void)
{
    uint32_t n = 100, now, delta, prev = 0;

    __asm__ volatile(ZICSR_ON
                     "1:  addi  %[n], %[n], -1\n"
                     "    csrr  %[now], mcycle\n"
                     "    sub   %[delta], %[now], %[prev]\n"
                     "    mv    %[prev], %[now]\n"
                     "    bnez  %[n], 1b" ZICSR_OFF
                     : [n] "+r"(n), [now] "=&r"(now), [delta] "=&r"(delta),
                       [prev] "+r"(prev));
    printf("csrloop: 100 reads of mcycle\n");
    printf("perf: cycles per iteration %u\n", (unsigned) delta);
    return 0;
}
