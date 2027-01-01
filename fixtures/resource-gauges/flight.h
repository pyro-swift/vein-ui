// One serial offscreen trial per process at a time. Completion runs on Metal's thread.
#include <assert.h>
#include <stdatomic.h>
#include <stdio.h>

static atomic_bool observing;
static atomic_uint submitted, completed, outstanding, peak, failures;

static void flight_begin(bool enabled) {
    assert(!outstanding);
    submitted = completed = peak = failures = 0;
    observing = enabled;
}

static void flight_submit(void) {
    if (!observing) return;
    ++submitted;
    unsigned live = ++outstanding;
    // Only the submitting thread updates the high-water mark.
    if (live > peak) peak = live;
}

static void flight_complete(bool success) {
    if (!observing) return;
    if (!success) ++failures;
    ++completed;
    assert(atomic_fetch_sub(&outstanding, 1) > 0);
}

static void flight_end(unsigned trial, bool enabled) {
    assert(submitted == (enabled ? 12u : 0u));
    assert(completed == submitted && !outstanding && !failures);
    assert(peak == (unsigned)enabled);
    printf("FLIGHTS trial=%u enabled=%u submitted=%u completed=%u peak=%u remaining=%u\n",
           trial, enabled, atomic_load(&submitted), atomic_load(&completed),
           atomic_load(&peak), atomic_load(&outstanding));
}
