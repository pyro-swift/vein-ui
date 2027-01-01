#!/usr/bin/env bash
# Exercise the staged C reducer without requiring a Linux display or GPU.
set -euo pipefail
cd "${1:?pass staged Blood root}/pkg/ui/linux"
tmp=$(mktemp -d)
trap 'rm -f "$tmp/test"; rmdir "$tmp"' EXIT
{
cat <<'C'
#include <assert.h>
#include <stdbool.h>
#include <pthread.h>
#include <stdint.h>
static unsigned samples;
static uint64_t mono_ns(void) { return ++samples; }
C
grep '^#define UI_LINUX_RECEIPT_' ui_linux.h
sed -n '/^typedef struct UiLinuxReceipt {/,/^} UiLinuxReceipt;/p' ui_linux.h
echo 'typedef struct { pthread_mutex_t mu;'
sed -n '/bool *receipt_armed;/,/receipt_count;/p' shell_linux.h
echo '} LinuxShell;'
sed -n '/^static void linux_receipt_push_locked(/,/^}/p; /^static void linux_finish_armed_receipt(/,/^}/p' shell_linux.c
cat <<'C'
int main(void) {
    LinuxShell s = {.mu=PTHREAD_MUTEX_INITIALIZER,.receipt_arm_dgen=2,.receipt_arm_lgen=3,
                    .receipt_arm_host=9,.receipt_arm_wid=7,.receipt_arm_rev=8};
    for (unsigned i=0;i<6;i++) {
        s.receipt_armed=true;
        s.receipt_arm_serial=i+1;
        s.receipt_arm_strict=i!=5;
        unsigned target=i%2 ? UI_LINUX_RECEIPT_FLAG_SWAPCHAIN : UI_LINUX_RECEIPT_FLAG_OFFSCREEN;
        linux_finish_armed_receipt(&s,i==2?1:2,i==3?4:3,
            i==4?UI_LINUX_RECEIPT_UNKNOWN:UI_LINUX_RECEIPT_SUBMITTED,target);
        linux_finish_armed_receipt(&s,2,3,UI_LINUX_RECEIPT_SUBMITTED,target);
        assert(s.receipt_count==i+1 && !s.receipt_armed);
        UiLinuxReceipt r=s.receipt_queue[i];
        assert(r.host_handle==9 && r.window_id==7 && r.stamp_rev==8 && r.submit_serial==i+1);
        if(i==5) {
            assert(samples==1 && r.status==UI_LINUX_RECEIPT_DISPLAYED && r.presented_ns==1);
            assert(r.flags==(target|UI_LINUX_RECEIPT_FLAG_PRESENTED_TIME));
        } else {
            assert(!samples && !r.presented_ns && r.flags==target);
            assert(r.status==(i<2?UI_LINUX_RECEIPT_SUBMITTED:
                              i<4?UI_LINUX_RECEIPT_DROPPED:UI_LINUX_RECEIPT_UNKNOWN));
        }
    }
    pthread_mutex_destroy(&s.mu);
}
C
} | "${CC:-cc}" -std=c11 -Wall -Wextra -Werror -pthread -x c - -o "$tmp/test"
"$tmp/test"
echo STAGED_LINUX_RECEIPT_OK
