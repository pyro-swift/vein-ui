// Native Mac #140 resource gauge diagnostic: separates CPU CGContext/CGImage backing,
// Metal IOSurface/atlas/staging/targets, and OS RSS vs ri_phys_footprint vs GPU UMA.
// Supports --headless (no WindowServer) and --onscreen (owned NSWindow with --confirm-owned-window).
#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <CoreGraphics/CoreGraphics.h>
#include "ui_abi.h"
#include "native_cpu_raster.h"
#include <assert.h>
#include <libproc.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <time.h>

typedef struct {
    uint64_t ts_ns;
    uint64_t cpu_us;
    uint64_t rss_bytes;
    uint64_t phys_footprint_bytes;
} OsSample;

static uint64_t mono_ns(void) {
    struct timespec ts;
    assert(clock_gettime(CLOCK_MONOTONIC, &ts) == 0);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static OsSample sample_os(void) {
    struct rusage r = {0};
    struct rusage_info_v4 v4 = {0};
    struct proc_taskinfo t = {0};
    assert(getrusage(RUSAGE_SELF, &r) == 0);
    assert(proc_pid_rusage(getpid(), RUSAGE_INFO_V4, (rusage_info_t *)&v4) == 0);
    assert(proc_pidinfo(getpid(), PROC_PIDTASKINFO, 0, &t, sizeof t) == sizeof t);
    OsSample out;
    out.ts_ns = mono_ns();
    out.cpu_us = ((uint64_t)r.ru_utime.tv_sec + (uint64_t)r.ru_stime.tv_sec) * 1000000ull
        + (uint64_t)r.ru_utime.tv_usec + (uint64_t)r.ru_stime.tv_usec;
    out.rss_bytes = (uint64_t)t.pti_resident_size;
    out.phys_footprint_bytes = (uint64_t)v4.ri_phys_footprint;
    return out;
}

typedef enum {
    DOM_CPU_CTX = 0,
    DOM_CPU_IMG = 1,
    DOM_GPU_DRAWABLE = 2,
    DOM_GPU_ATLAS = 3,
    DOM_GPU_STAGING = 4,
    DOM_GPU_TARGET = 5,
    DOM_GPU_UPLOADED = 6,
    DOM_COUNT = 7
} DomainKind;

typedef struct {
    bool enabled;
    bool valid;
    uint64_t next_token;
    uint64_t active_bytes[DOM_COUNT];
    uint64_t peak_bytes[DOM_COUNT];
    uint64_t alloc_count[DOM_COUNT];
    uint64_t release_count[DOM_COUNT];
    uint64_t tokens[256];
    uint64_t token_bytes[256];
    uint8_t  token_dom[256];
    uint32_t token_count;
} NativeLedgerC;

static void ledger_init(NativeLedgerC *l, bool enabled) {
    memset(l, 0, sizeof *l);
    l->enabled = enabled;
    l->valid = true;
    l->next_token = 1ull;
}

static uint64_t ledger_alloc(NativeLedgerC *l, DomainKind dom, uint64_t bytes) {
    if (!l->enabled) return 0ull;
    if (!l->valid || bytes == 0ull || l->token_count >= 256u) {
        l->valid = false;
        return 0ull;
    }
    uint64_t tok = l->next_token++;
    l->active_bytes[dom] += bytes;
    if (l->active_bytes[dom] > l->peak_bytes[dom]) l->peak_bytes[dom] = l->active_bytes[dom];
    l->alloc_count[dom]++;
    uint32_t ix = l->token_count++;
    l->tokens[ix] = tok;
    l->token_bytes[ix] = bytes;
    l->token_dom[ix] = (uint8_t)dom;
    return tok;
}

static bool ledger_release(NativeLedgerC *l, uint64_t tok, DomainKind dom, uint64_t bytes) {
    if (!l->enabled) return true;
    if (tok == 0ull || !l->valid) { l->valid = false; return false; }
    for (uint32_t i = 0; i < l->token_count; i++) {
        if (l->tokens[i] == tok) {
            if (l->token_dom[i] != (uint8_t)dom || l->token_bytes[i] != bytes || l->active_bytes[dom] < bytes) {
                l->valid = false;
                return false;
            }
            l->active_bytes[dom] -= bytes;
            l->release_count[dom]++;
            l->tokens[i] = l->tokens[l->token_count - 1u];
            l->token_bytes[i] = l->token_bytes[l->token_count - 1u];
            l->token_dom[i] = l->token_dom[l->token_count - 1u];
            l->token_count--;
            return true;
        }
    }
    l->valid = false;
    return false;
}

static bool ledger_balanced(const NativeLedgerC *l) {
    if (!l->valid || l->token_count != 0u) return false;
    for (int d = 0; d < DOM_COUNT; d++) {
        if (l->active_bytes[d] != 0ull || l->alloc_count[d] != l->release_count[d]) return false;
    }
    return true;
}

static void build_scene_packet(QuadInst q[16], TextRun r[16], char labels[1024], size_t *out_len, unsigned step) {
    memset(q, 0, sizeof(QuadInst) * 16);
    memset(r, 0, sizeof(TextRun) * 16);
    for (unsigned i = 0; i < 16; i++) {
        q[i].rect = (blood_f32x4){ 10.f + (i % 4) * 200.f, 20.f + (i / 4) * 40.f, 180.f, 32.f };
        q[i].fill = (blood_f16x4){ 0.08f, 0.14f, 0.24f, 1.0f };
    }
    size_t off = 0;
    for (unsigned i = 0; i < 16; i++) {
        int n = snprintf(labels + off, 1024 - off, "Gauge %u.%u", i, step % 100);
        assert(n > 0 && off + (size_t)n < 1024);
        r[i] = (TextRun){
            .rect = { 16.f + (i % 4) * 200.f, 26.f + (i / 4) * 40.f, 168.f, 20.f },
            .size_milli = 208, .face = 0, .rgba = { 245, 248, 255, 255 },
            .byte_off = (uint32_t)off, .byte_len = (uint32_t)n, .align = 0x20
        };
        off += (size_t)n;
    }
    *out_len = off;
}

static void run_headless_pair_trial(unsigned trial_idx, bool enabled) {
    NativeLedgerC ledger;
    ledger_init(&ledger, enabled);
    OsSample s0 = sample_os();
    uint64_t t0 = mono_ns();

    // 1. Headless Metal renderer (offscreen target + glyph/icon atlas + staging + uploaded RGBA8).
    UiMetal *m = ui_metal_create(NULL, 960u, 680u, 2.0f, true);
    assert(m != NULL);
    uint64_t tok_atlas_mono = ledger_alloc(&ledger, DOM_GPU_ATLAS, 2048ull * 2048ull);
    uint64_t tok_atlas_color = ledger_alloc(&ledger, DOM_GPU_ATLAS, 1024ull * 1024ull * 4ull);
    uint64_t tok_stage = ledger_alloc(&ledger, DOM_GPU_STAGING, 256ull * 1024ull * 3ull);
    uint64_t target_bytes = 1920ull * 1360ull * 4ull;
    uint64_t tok_target = ledger_alloc(&ledger, DOM_GPU_TARGET, target_bytes);

    uint8_t rgba[64 * 64 * 4];
    memset(rgba, 0x80, sizeof rgba);
    uint32_t img_id = ui_metal_upload_image(m, 0u, rgba, sizeof rgba, 64u, 64u);
    assert(img_id != 0u);
    uint64_t tok_img_gpu = ledger_alloc(&ledger, DOM_GPU_UPLOADED, 64ull * 64ull * 4ull);

    QuadInst q[16]; TextRun r[16]; char labels[1024]; size_t text_len = 0;
    for (unsigned step = 0; step < 12; step++) {
        build_scene_packet(q, r, labels, &text_len, step);
        uint64_t us = ui_metal_render_frame(
            m, q, 16u, NULL, 0u, NULL, 0u, r, 16u, (const uint8_t *)labels, text_len,
            NULL, 0u, NULL, 0u, NULL, 0u, 0.0f, UI_METAL_FRAME_OFFSCREEN
        );
        assert(us > 0ull);
    }

    // 2. Real Mac CPU CGContext + CGImage backing (separate CPU domain, never summed with Metal).
    UiCpuSurface *cpu = calloc(1, sizeof *cpu);
    assert(cpu != NULL);
    cpu->generation = 1;
    uint64_t st = ui_cpu_render(cpu, 960u, 680u, 2.0, q, 16u, r, 16u, (const uint8_t *)labels, text_len, NULL, 0u, NULL, 0u, 0u, 0u, 0u);
    assert(st == UI_CPU_ACCEPTED && cpu->retained && cpu->image);
    uint64_t cpu_ctx_b = (uint64_t)CGBitmapContextGetBytesPerRow(cpu->retained) * (uint64_t)CGBitmapContextGetHeight(cpu->retained);
    uint64_t cpu_img_b = (uint64_t)CGImageGetBytesPerRow(cpu->image) * (uint64_t)CGImageGetHeight(cpu->image);
    uint64_t tok_cpu_ctx = ledger_alloc(&ledger, DOM_CPU_CTX, cpu_ctx_b);
    uint64_t tok_cpu_img = ledger_alloc(&ledger, DOM_CPU_IMG, cpu_img_b);
    assert(cpu_ctx_b == 1920ull * 1360ull * 4ull);

    OsSample s_live = sample_os();
    if (enabled) {
        assert(ledger.active_bytes[DOM_CPU_CTX] == cpu_ctx_b);
        assert(ledger.active_bytes[DOM_CPU_IMG] == cpu_img_b);
        assert(ledger.active_bytes[DOM_GPU_TARGET] == target_bytes);
        assert(ledger.active_bytes[DOM_GPU_UPLOADED] == 64ull * 64ull * 4ull);
    }

    // 3. Retire CPU backing & release GPU image / destroy headless Metal.
    ui_cpu_retire(cpu);
    assert(ledger_release(&ledger, tok_cpu_ctx, DOM_CPU_CTX, cpu_ctx_b));
    assert(ledger_release(&ledger, tok_cpu_img, DOM_CPU_IMG, cpu_img_b));
    ui_cpu_destroy(cpu);

    ui_metal_release_image(m, img_id);
    assert(ledger_release(&ledger, tok_img_gpu, DOM_GPU_UPLOADED, 64ull * 64ull * 4ull));
    ui_metal_destroy(m);
    assert(ledger_release(&ledger, tok_target, DOM_GPU_TARGET, target_bytes));
    assert(ledger_release(&ledger, tok_stage, DOM_GPU_STAGING, 256ull * 1024ull * 3ull));
    assert(ledger_release(&ledger, tok_atlas_color, DOM_GPU_ATLAS, 1024ull * 1024ull * 4ull));
    assert(ledger_release(&ledger, tok_atlas_mono, DOM_GPU_ATLAS, 2048ull * 2048ull));
    bool balanced = ledger_balanced(&ledger);
    assert(balanced);

    // Negative check on duplicate release when enabled.
    if (enabled) {
        assert(!ledger_release(&ledger, tok_cpu_ctx, DOM_CPU_CTX, cpu_ctx_b));
        assert(!ledger.valid);
    }

    uint64_t elapsed_ns = mono_ns() - t0;
    OsSample s_end = sample_os();
    printf("NATIVE_GAUGE_HEADLESS trial=%u enabled=%u elapsed_ns=%llu cpu_us=%llu "
           "rss_live=%llu footprint_live=%llu rss_end=%llu footprint_end=%llu "
           "peak_cpu_ctx=%llu peak_cpu_img=%llu peak_gpu_atlas=%llu peak_gpu_stage=%llu peak_gpu_target=%llu peak_gpu_uploaded=%llu balanced=%u\n",
           trial_idx, enabled ? 1u : 0u, (unsigned long long)elapsed_ns,
           (unsigned long long)(s_end.cpu_us - s0.cpu_us),
           (unsigned long long)s_live.rss_bytes, (unsigned long long)s_live.phys_footprint_bytes,
           (unsigned long long)s_end.rss_bytes, (unsigned long long)s_end.phys_footprint_bytes,
           (unsigned long long)ledger.peak_bytes[DOM_CPU_CTX], (unsigned long long)ledger.peak_bytes[DOM_CPU_IMG],
           (unsigned long long)ledger.peak_bytes[DOM_GPU_ATLAS], (unsigned long long)ledger.peak_bytes[DOM_GPU_STAGING],
           (unsigned long long)ledger.peak_bytes[DOM_GPU_TARGET], (unsigned long long)ledger.peak_bytes[DOM_GPU_UPLOADED],
           balanced ? 1u : 0u);
}

static void run_onscreen_probe(void) {
    NativeLedgerC ledger;
    ledger_init(&ledger, true);

    // 1. Owned Metal NSWindow + CAMetalLayer + IOSurface drawables.
    const char *mtitle = "Vein #140 Native Metal Gauge";
    uint64_t mh = blood_ui_open(960u, 680u, (const uint8_t *)mtitle, strlen(mtitle),
                                UI_WINDOW_STANDARD | UI_WINDOW_START_HIDDEN | UI_WINDOW_NO_KEY);
    assert(mh != 0ull);
    blood_ui_set_visible(mh, 1u);
    QuadInst q[16]; TextRun r[16]; char labels[1024]; size_t text_len = 0;
    build_scene_packet(q, r, labels, &text_len, 1u);
    for (unsigned i = 0; i < 4; i++) {
        assert(blood_ui_present_frame(mh, q, 16u, NULL, 0u, NULL, 0u, r, 16u,
                                      (const uint8_t *)labels, text_len, NULL, 0u, NULL, 0u, NULL, 0u, 2u, 0u) > 0ull);
        HostEvent ev[16];
        (void)blood_ui_poll(mh, 30u, ev, 16u);
    }
    uint64_t pix = blood_ui_read_pixels(mh, NULL, 0ull);
    uint32_t pw = (uint32_t)(pix & 0xFFFFFFFFu), ph = (uint32_t)(pix >> 32);
    uint64_t ios_bytes = (uint64_t)pw * (uint64_t)ph * 4ull * 3ull;
    uint64_t tok_ios = ledger_alloc(&ledger, DOM_GPU_DRAWABLE, ios_bytes > 0 ? ios_bytes : 1920ull * 1360ull * 4ull * 3ull);
    OsSample metal_live = sample_os();
    blood_ui_set_visible(mh, 0u);
    assert(ledger_release(&ledger, tok_ios, DOM_GPU_DRAWABLE, ios_bytes > 0 ? ios_bytes : 1920ull * 1360ull * 4ull * 3ull));
    OsSample metal_hidden = sample_os();
    assert(blood_ui_close(mh) == 0ull);

    // 2. Owned CPU NSWindow (BLOOD_UI_MAC_CPU_RASTER=1) + CGContext/CGImage telemetry.
    assert(setenv("BLOOD_UI_MAC_CPU_RASTER", "1", 1) == 0);
    const char *ctitle = "Vein #140 Native CPU Gauge";
    uint64_t ch = blood_ui_open(960u, 680u, (const uint8_t *)ctitle, strlen(ctitle),
                                UI_WINDOW_STANDARD | UI_WINDOW_START_HIDDEN | UI_WINDOW_NO_KEY);
    assert(ch != 0ull);
    assert(blood_ui_present_frame(ch, q, 16u, NULL, 0u, NULL, 0u, r, 16u,
                                  (const uint8_t *)labels, text_len, NULL, 0u, NULL, 0u, NULL, 0u, 2u, 0u) > 0ull);
    blood_ui_set_visible(ch, 1u);
    uint64_t cmem[6] = {0};
    assert(blood_mac_cpu_memory_status(ch, cmem, 6u) == 6u);
    assert(cmem[0] > 0ull && cmem[1] > 0ull && cmem[3] > cmem[4]);
    uint64_t tok_cctx = ledger_alloc(&ledger, DOM_CPU_CTX, cmem[0]);
    uint64_t tok_cimg = ledger_alloc(&ledger, DOM_CPU_IMG, cmem[1]);
    OsSample cpu_live = sample_os();
    assert(blood_ui_set_visible(ch, 0u) == 1u);
    assert(blood_mac_cpu_memory_status(ch, cmem, 6u) == 6u);
    assert(cmem[0] == 0ull && cmem[1] == 0ull && cmem[3] == cmem[4]);
    assert(ledger_release(&ledger, tok_cctx, DOM_CPU_CTX, ledger.active_bytes[DOM_CPU_CTX]));
    assert(ledger_release(&ledger, tok_cimg, DOM_CPU_IMG, ledger.active_bytes[DOM_CPU_IMG]));
    OsSample cpu_hidden = sample_os();
    assert(blood_ui_close(ch) == 0ull);
    assert(ledger_balanced(&ledger));

    printf("NATIVE_GAUGE_ONSCREEN metal_live_rss=%llu metal_live_fp=%llu metal_hidden_fp=%llu "
           "cpu_live_rss=%llu cpu_live_fp=%llu cpu_hidden_fp=%llu cpu_ctx_peak=%llu gpu_ios_peak=%llu\n",
           (unsigned long long)metal_live.rss_bytes, (unsigned long long)metal_live.phys_footprint_bytes,
           (unsigned long long)metal_hidden.phys_footprint_bytes,
           (unsigned long long)cpu_live.rss_bytes, (unsigned long long)cpu_live.phys_footprint_bytes,
           (unsigned long long)cpu_hidden.phys_footprint_bytes,
           (unsigned long long)ledger.peak_bytes[DOM_CPU_CTX],
           (unsigned long long)ledger.peak_bytes[DOM_GPU_DRAWABLE]);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        bool onscreen = (argc == 2 && strcmp(argv[1], "--onscreen") == 0);
        // Alternating enabled/disabled pairs (3 reps each = 6 trials).
        const bool modes[6] = { false, true, true, false, false, true };
        for (unsigned i = 0; i < 6; i++) {
            run_headless_pair_trial(i + 1u, modes[i]);
        }
        if (onscreen) {
            run_onscreen_probe();
        }
        puts("MAC_NATIVE_GAUGE_OK");
        return 0;
    }
}
