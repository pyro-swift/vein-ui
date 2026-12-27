#include <assert.h>
#include <stdio.h>
#include "idle_reclaim.h"
int main(void) {
    unsigned accepted=0;
    for(unsigned bits=0;bits<8192;bits++) {
        bool got=idle_reclaim_admissible(bits&1,bits&2,bits&4,bits&8,bits&16,
            bits&32,bits&64,bits&128,bits&256,bits&512,bits&1024,bits&2048,bits&4096);
        /* Exact owner, occupied submitted released slot, no active work or callbacks.
         * Unknown/dropped without release is covered independently of status. */
        bool expected=bits==(1u|32u|64u|128u|256u|512u);
        assert(got==expected);accepted+=got;
    }
    assert(accepted==1);
    puts("WAYLAND_IDLE_RECLAIM_OK cases=8192 accepted=1");
}
