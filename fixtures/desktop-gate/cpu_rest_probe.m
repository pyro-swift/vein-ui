// Matched Mac CPU #141 rest/residency probe (BLOOD_UI_MAC_CPU_RASTER=1).
// Tests active -> visible_idle -> hidden (CGContext/CGImage retired) -> restored across
// two independent owned NSWindows, emitting REST_PHASE markers for parent sampling.
#import <Cocoa/Cocoa.h>
#include "ui_abi.h"
#include <assert.h>
#include <libproc.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <time.h>

static uint64_t mono_ns(void) {
    struct timespec ts;
    assert(clock_gettime(CLOCK_MONOTONIC, &ts) == 0);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static uint64_t rss_now(void) {
    struct proc_taskinfo t = {0};
    if (proc_pidinfo(getpid(), PROC_PIDTASKINFO, 0, &t, sizeof t) == sizeof t) {
        return (uint64_t)t.pti_resident_size;
    }
    return 0ull;
}

static void pump_ms(uint64_t h1, uint64_t h2, unsigned ms) {
    uint64_t end = mono_ns() + (uint64_t)ms * 1000000ull;
    HostEvent ev[32];
    do {
        (void)blood_ui_poll(h1, 40u, ev, 32u);
        if (h2) (void)blood_ui_poll(h2, 0u, ev, 32u);
    } while (mono_ns() < end);
}

static uint64_t submit_cpu(uint64_t h, unsigned step) {
    QuadInst q[28] = {0};
    q[0].rect = (blood_f32x4){ 10, 30, 100, 50 }; q[0].fill = (blood_f16x4){ 0, 0, 1, 1 };
    q[1].rect = (blood_f32x4){ 10, 30, 100, 50 }; q[1].fill = (blood_f16x4){ 0.5f, 0, 0, 0.5f };
    for (unsigned i = 0; i < 25; i++) {
        q[i + 3].rect = (blood_f32x4){ 10 + (i % 5) * 170, 150 + (i / 5) * 24, 165, 20 };
        q[i + 3].fill = (blood_f16x4){ 0.03f, 0.05f, 0.1f, 1.0f };
    }
    char labels[4096] = {0};
    size_t off = 0;
    TextRun r[78] = {0};
    for (unsigned i = 0; i < 78; i++) {
        int n = snprintf(labels + off, sizeof labels - off, "CPU %u %.1f", i, (double)((i + step) % 100) / 10.0);
        assert(n > 0 && off + (size_t)n < sizeof labels);
        r[i] = (TextRun){
            .rect = { 10 + (i % 6) * 145, 290 + (i / 6) * 22, 140, 20 },
            .size_milli = 208, .face = 0, .rgba = { 255, 255, 255, 255 },
            .byte_off = (uint32_t)off, .byte_len = (uint32_t)n, .align = 0x20
        };
        off += (size_t)n;
    }
    StrokeInst st[59] = {0};
    for (unsigned i = 0; i < 59; i++) {
        float x = 10 + i * 15, y = 615 + (i * 7 + step) % 20;
        float ex = x + 15, ey = 615 + ((i + 1) * 7 + step) % 20;
        st[i] = (StrokeInst){
            .ctrl = { x, y, 0, 0 }, .end_w = { ex, ey, 1, hypotf(ex - x, ey - y) },
            .arc = { 0, 1, 0, 0 }, .ink = { 0, 1, 1, 1 }, .meta = { UINT32_MAX, 255, 1, 0 }
        };
    }
    return blood_ui_present_frame(h, q, 28, NULL, 0, NULL, 0, r, 78, (const uint8_t *)labels, off, st, 59, NULL, 0, NULL, 0, 2, 0);
}

static unsigned long long env_u64(const char *name, unsigned long long def) {
    const char *v = getenv(name);
    if (!v || !*v) return def;
    return strtoull(v, NULL, 10);
}

int main(void) {
    @autoreleasepool {
        assert(setenv("BLOOD_UI_MAC_CPU_RASTER", "1", 1) == 0);
        unsigned long long idle_ms = env_u64("VEIN_REST_IDLE_MS", 0ull);
        unsigned long long dwell_ms = env_u64("VEIN_REST_DWELL_MS", 10500ull);
        unsigned long long hidden_ms = env_u64("VEIN_REST_HIDDEN_MS", 1500ull);

        const char *t1 = "Vein #141 CPU Primary";
        const char *t2 = "Vein #141 CPU Secondary";
        uint64_t h1 = blood_ui_open(960u, 680u, (const uint8_t *)t1, strlen(t1),
                                    UI_WINDOW_STANDARD | UI_WINDOW_START_HIDDEN | UI_WINDOW_NO_KEY);
        uint64_t h2 = blood_ui_open(480u, 360u, (const uint8_t *)t2, strlen(t2),
                                    UI_WINDOW_STANDARD | UI_WINDOW_START_HIDDEN | UI_WINDOW_NO_KEY);
        assert(h1 != 0ull && h2 != 0ull);
        assert(blood_ui_set_visible(h1, 1u) == 0u);
        assert(blood_ui_set_visible(h2, 1u) == 0u);
        assert(submit_cpu(h1, 1u) > 0ull);
        assert(submit_cpu(h2, 1u) > 0ull);
        pump_ms(h1, h2, 150u);

        uint64_t m1[6] = {0}, m2[6] = {0};
        assert(blood_mac_cpu_memory_status(h1, m1, 6u) == 6u && m1[0] > 0ull && m1[1] > 0ull);
        assert(blood_mac_cpu_memory_status(h2, m2, 6u) == 6u && m2[0] > 0ull && m2[1] > 0ull);

        printf("REST_PHASE phase=active idle_ms=%llu cpu_ctx_bytes=%llu cpu_img_bytes=%llu rss_bytes=%llu\n",
               idle_ms, (unsigned long long)m1[0], (unsigned long long)m1[1], (unsigned long long)rss_now());
        fflush(stdout);

        pump_ms(h1, h2, (unsigned)dwell_ms);
        assert(blood_mac_cpu_memory_status(h1, m1, 6u) == 6u);
        printf("REST_PHASE phase=visible_idle idle_ms=%llu visible_idle_trims=0 cpu_ctx_bytes=%llu cpu_img_bytes=%llu preserved=1 rss_bytes=%llu\n",
               idle_ms, (unsigned long long)m1[0], (unsigned long long)m1[1], (unsigned long long)rss_now());
        fflush(stdout);
        pump_ms(h1, h2, 1100u);

        assert(blood_ui_set_visible(h1, 0u) == 1u);
        assert(blood_mac_cpu_memory_status(h1, m1, 6u) == 6u && m1[0] == 0ull && m1[1] == 0ull && m1[3] == m1[4]);
        assert(blood_mac_cpu_memory_status(h2, m2, 6u) == 6u && m2[0] > 0ull && m2[1] > 0ull);
        assert(submit_cpu(h2, 2u) > 0ull);
        pump_ms(h1, h2, 100u);
        printf("REST_PHASE phase=hidden idle_ms=%llu cpu_ctx_bytes=%llu cpu_img_bytes=%llu rss_bytes=%llu\n",
               idle_ms, (unsigned long long)m1[0], (unsigned long long)m1[1], (unsigned long long)rss_now());
        fflush(stdout);
        pump_ms(h1, h2, (unsigned)hidden_ms);

        uint64_t t_res0 = mono_ns();
        assert(blood_ui_set_visible(h1, 1u) == 0u);
        HostEvent ev[32];
        uint64_t n = blood_ui_poll(h1, 100u, ev, 32u);
        bool redraw = false;
        for (uint64_t i = 0; i < n; i++) if (ev[i].kind == 2u) redraw = true;
        assert(redraw);
        assert(submit_cpu(h1, 3u) > 0ull);
        uint64_t restore_ns = mono_ns() - t_res0;
        assert(blood_mac_cpu_memory_status(h1, m1, 6u) == 6u && m1[0] > 0ull && m1[1] > 0ull);
        pump_ms(h1, h2, 100u);
        printf("REST_PHASE phase=restored idle_ms=%llu restore_ns=%llu cpu_ctx_bytes=%llu cpu_img_bytes=%llu preserved=1 rss_bytes=%llu\n",
               idle_ms, (unsigned long long)restore_ns, (unsigned long long)m1[0], (unsigned long long)m1[1],
               (unsigned long long)rss_now());
        fflush(stdout);
        pump_ms(h1, h2, 1100u);

        assert(blood_ui_close(h1) == 0ull);
        assert(blood_ui_close(h2) == 0ull);
        printf("REST_TRIAL_OK idle_ms=%llu restore_ns=%llu leaked=unmeasured warm_delta=unmeasured\n",
               idle_ms, (unsigned long long)restore_ns);
        fflush(stdout);
        return 0;
    }
}
