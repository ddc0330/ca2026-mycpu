// SPDX-License-Identifier: MIT
// gcdcount (T3 Q3): the performance counters around a function of my own,
// Euclid's algorithm on (144, i) for i = 1 .. 12, measured as perf does: event
// n on mhpmcounter<n + 2>, all counters frozen with mcountinhibit, zeroed,
// released for the function and frozen again. Built with -DFREEZE_LATE, the
// final write of mcountinhibit comes one instruction later: after the read of
// mcycle instead of before it.
//
// Class privileged: the machine-mode counters and mcountinhibit, MyCPU with
// Zicsr only.

#include <mmio.h>
#include <stdint.h>
#include <stdio.h>

// Every program is built for every ARCH (also without Zicsr, where this one is
// never run): its CSR instructions are assembled with Zicsr enabled locally.
#define ZICSR_ON ".option push\n.option arch, +zicsr\n"
#define ZICSR_OFF "\n.option pop"

#define CSRR(csr)                                                         \
    ({                                                                    \
        uint32_t v_;                                                      \
        __asm__ volatile(ZICSR_ON "csrr %0, " #csr ZICSR_OFF : "=r"(v_)); \
        v_;                                                               \
    })
#define CSRW(csr, v) \
    __asm__ volatile(ZICSR_ON "csrw " #csr ", %0" ZICSR_OFF : : "r"(v))

#define INHIBIT_ALL 0x7fdu  // CY, IR, HPM3..HPM10

static const char *const names[8] = {
    "divider busy", "taken branch or jump", "trap taken",  "load-use stall",
    "flush bubble", "I-side wait",          "D-side wait", "other",
};

// volatile, so that the compiler cannot turn the remainders into multiplies
static volatile uint32_t dividend = 144;

// The measured function: one loop over i, and Euclid's remainder loop in it.
__attribute__((noinline)) static uint32_t my_work(uint32_t n)
{
    uint32_t sum = 0;

    for (uint32_t i = 1; i <= n; i++) {
        uint32_t a = dividend, b = i;

        while (b != 0) {
            uint32_t t = a % b;
            a = b;
            b = t;
        }
        sum += a;
    }
    return sum;
}

int main(void)
{
    uint32_t c[10];

    CSRW(mcountinhibit, INHIBIT_ALL);
    CSRW(mhpmevent3, HPM_EVENT_DIVIDER_BUSY);
    CSRW(mhpmevent4, HPM_EVENT_TAKEN_BRANCH);
    CSRW(mhpmevent5, HPM_EVENT_TRAP_TAKEN);
    CSRW(mhpmevent6, HPM_EVENT_LOAD_USE_STALL);
    CSRW(mhpmevent7, HPM_EVENT_FLUSH_BUBBLE);
    CSRW(mhpmevent8, HPM_EVENT_INSTRUCTION_WAIT);
    CSRW(mhpmevent9, HPM_EVENT_DATA_WAIT);
    CSRW(mhpmevent10, HPM_EVENT_OTHER);
    CSRW(mcycle, 0);
    CSRW(minstret, 0);
    CSRW(mhpmcounter3, 0);
    CSRW(mhpmcounter4, 0);
    CSRW(mhpmcounter5, 0);
    CSRW(mhpmcounter6, 0);
    CSRW(mhpmcounter7, 0);
    CSRW(mhpmcounter8, 0);
    CSRW(mhpmcounter9, 0);
    CSRW(mhpmcounter10, 0);
    CSRW(mcountinhibit, 0);

    uint32_t result = my_work(12);

#ifdef FREEZE_LATE
    c[0] = CSRR(mcycle);
    CSRW(mcountinhibit, INHIBIT_ALL);
#else
    CSRW(mcountinhibit, INHIBIT_ALL);
    c[0] = CSRR(mcycle);
#endif
    c[1] = CSRR(minstret);
    c[2] = CSRR(mhpmcounter3);
    c[3] = CSRR(mhpmcounter4);
    c[4] = CSRR(mhpmcounter5);
    c[5] = CSRR(mhpmcounter6);
    c[6] = CSRR(mhpmcounter7);
    c[7] = CSRR(mhpmcounter8);
    c[8] = CSRR(mhpmcounter9);
    c[9] = CSRR(mhpmcounter10);

    printf("sum of gcd(144, i), i = 1 .. 12: %u\n", (unsigned) result);
    printf("perf: mcycle %u\n", (unsigned) c[0]);
    printf("perf: minstret %u\n", (unsigned) c[1]);
    for (int e = 1; e <= 8; e++)
        printf("perf: event %d (%s) %u\n", e, names[e - 1],
               (unsigned) c[e + 1]);

    uint32_t partition = c[2] + c[5] + c[6] + c[7] + c[8] + c[9];
    int exact = c[0] - c[1] == partition;
    printf(
        "partition: mcycle - minstret %s the sum of events 1, 4, 5, 6, 7, 8\n",
        exact ? "equals" : "differs from");
    CSRW(mcountinhibit, 0);
    return 0;
}
