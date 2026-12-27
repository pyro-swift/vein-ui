/* Native Windows #140 backing gauge & #142 fence-safe rest/residency diagnostic.
 * Compiled on Windows against staged pkg/ui/win/{d3d12_win,shell_win,text_win,uia_win}.c
 * with patches/blood-v0.0.22-win-residency.patch applied.
 *
 * Modes:
 *   (default): runs 3+3 alternating (#140 enabled=0/1) headless D3D12 gauge trials,
 *              #142 fence-safe trim / hidden target reclaim / fault-injection / multi-window
 *              isolation checks (on active adapter: HW default or WARP via BLOOD_UI_FORCE_WARP=1).
 *   --rest-trial: runs a single active -> visible_idle -> hidden -> restored dwell trial
 *                 parametrized by VEIN_REST_IDLE_MS, VEIN_REST_DWELL_MS, VEIN_REST_HIDDEN_MS,
 *                 and VEIN_REST_MODE (hw|warp).
 */
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#ifndef UNICODE
#define UNICODE
#endif
#ifndef _UNICODE
#define _UNICODE
#endif
#ifndef COBJMACROS
#define COBJMACROS
#endif

#include <windows.h>
#include <psapi.h>
#include <assert.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ui_host_abi.h"
#include "win/ui_win.h"

typedef struct {
    uint64_t ts_ns;
    uint64_t cpu_us;
    uint64_t working_set_bytes;
    uint64_t private_bytes;
} WinOsSample;

static uint64_t mono_ns(void) {
    static LARGE_INTEGER freq = {0};
    if (freq.QuadPart <= 0) QueryPerformanceFrequency(&freq);
    LARGE_INTEGER ctr = {0};
    QueryPerformanceCounter(&ctr);
    uint64_t t = (uint64_t)ctr.QuadPart;
    uint64_t f = (uint64_t)freq.QuadPart;
    return (t / f) * 1000000000uLL + ((t % f) * 1000000000uLL) / f;
}

static uint64_t ft_to_us(FILETIME ft) {
    uint64_t ticks = ((uint64_t)ft.dwHighDateTime << 32u) | (uint64_t)ft.dwLowDateTime;
    return ticks / 10uLL;
}

static WinOsSample sample_os(void) {
    FILETIME ct, et, kt, ut;
    PROCESS_MEMORY_COUNTERS_EX pmc;
    memset(&pmc, 0, sizeof(pmc));
    pmc.cb = sizeof(pmc);
    GetProcessTimes(GetCurrentProcess(), &ct, &et, &kt, &ut);
    K32GetProcessMemoryInfo(GetCurrentProcess(), (PROCESS_MEMORY_COUNTERS *)&pmc, pmc.cb);
    WinOsSample s;
    s.ts_ns = mono_ns();
    s.cpu_us = ft_to_us(ut) + ft_to_us(kt);
    s.working_set_bytes = (uint64_t)pmc.WorkingSetSize;
    s.private_bytes = (uint64_t)pmc.PrivateUsage;
    return s;
}

typedef enum {
    DOM_CPU_CTX = 0,
    DOM_CPU_IMG = 1,
    DOM_GPU_TARGET = 2,
    DOM_GPU_ATLAS = 3,
    DOM_GPU_STAGING = 4,
    DOM_GPU_UPLOADED = 5,
    DOM_COUNT = 6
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
    memset(l, 0, sizeof(*l));
    l->enabled = enabled;
    l->valid = true;
    l->next_token = 1uLL;
}

static uint64_t ledger_alloc(NativeLedgerC *l, DomainKind dom, uint64_t bytes) {
    if (!l->enabled) return 0uLL;
    if (!l->valid || bytes == 0uLL || l->token_count >= 256u) {
        l->valid = false;
        return 0uLL;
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
    if (tok == 0uLL || !l->valid) { l->valid = false; return false; }
    for (uint32_t i = 0u; i < l->token_count; i++) {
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
        if (l->active_bytes[d] != 0uLL || l->alloc_count[d] != l->release_count[d]) return false;
    }
    return true;
}

static void build_scene(QuadInst q[16], TextRun r[16], char labels[1024], size_t *out_len, unsigned step) {
    memset(q, 0, sizeof(QuadInst) * 16u);
    memset(r, 0, sizeof(TextRun) * 16u);
    for (unsigned i = 0u; i < 16u; i++) {
        q[i].rect = (blood_f32x4){ 10.0f + (float)(i % 4u) * 200.0f, 20.0f + (float)(i / 4u) * 40.0f, 180.0f, 32.0f };
        q[i].fill = ui_f16x4(0.08f, 0.14f, 0.24f, 1.0f);
    }
    size_t off = 0u;
    for (unsigned i = 0u; i < 16u; i++) {
        int n = snprintf(labels + off, 1024u - off, "Gauge %u.%u", i, step % 100u);
        assert(n > 0 && off + (size_t)n < 1024u);
        r[i] = (TextRun){
            .rect = { 16.0f + (float)(i % 4u) * 200.0f, 26.0f + (float)(i / 4u) * 40.0f, 168.0f, 20.0f },
            .size_milli = 208u, .face = 0u, .rgba = { 245u, 248u, 255u, 255u },
            .byte_off = (uint32_t)off, .byte_len = (uint32_t)n, .align = 0x20u
        };
        off += (size_t)n;
    }
    *out_len = off;
}

static bool env_is_warp(void) {
    char buf[16] = {0};
    DWORD n = GetEnvironmentVariableA("BLOOD_UI_FORCE_WARP", buf, (DWORD)sizeof(buf));
    return n > 0 && n < (DWORD)sizeof(buf) && strcmp(buf, "1") == 0;
}

static void run_gauge_trial(unsigned trial_idx, bool enabled) {
    NativeLedgerC ledger;
    ledger_init(&ledger, enabled);
    WinOsSample s0 = sample_os();
    uint64_t t0 = mono_ns();

    UiWinSurface surf = { .kind = UI_WIN_SURFACE_HEADLESS, .hwnd = NULL, .prefer_warp = env_is_warp() };
    UiGpu *g = ui_gpu_create(&surf, 960u, 680u, 1.0f);
    assert(g != NULL);

    uint64_t mem[8] = {0};
    assert(ui_gpu_memory_status(g, mem, 8uLL) == 8uLL);
    assert(mem[0] > 0uLL && mem[1] > 0uLL && mem[2] > 0uLL);
    uint64_t init_target = mem[0], init_atlas = mem[1], init_stage = mem[2];

    uint64_t tok_target = ledger_alloc(&ledger, DOM_GPU_TARGET, init_target);
    uint64_t tok_atlas = ledger_alloc(&ledger, DOM_GPU_ATLAS, init_atlas);
    uint64_t tok_stage = ledger_alloc(&ledger, DOM_GPU_STAGING, init_stage);

    uint8_t rgba[64 * 64 * 4];
    memset(rgba, 0x80, sizeof(rgba));
    uint32_t img_id = ui_gpu_upload_image(g, 0u, rgba, sizeof(rgba), 64u, 64u);
    assert(img_id != 0u);
    assert(ui_gpu_memory_status(g, mem, 8uLL) == 8uLL && mem[3] == 64uLL * 64uLL * 4uLL);
    uint64_t tok_img = ledger_alloc(&ledger, DOM_GPU_UPLOADED, mem[3]);

    QuadInst q[16]; TextRun r[16]; char labels[1024]; size_t text_len = 0u;
    for (unsigned step = 0u; step < 12u; step++) {
        build_scene(q, r, labels, &text_len, step);
        uint64_t us = ui_gpu_render(g, q, 16u, NULL, 0u, r, 16u, (const uint8_t *)labels, text_len,
                                    NULL, 0u, NULL, 0u, NULL, 0u, 0.0f, UI_PRESENT_OFFSCREEN);
        assert(us > 0uLL);
    }

    uint64_t need = ui_gpu_read_pixels(g, NULL, 0uLL);
    uint32_t pw = (uint32_t)(need >> 32u), ph = (uint32_t)(need & 0xFFFFFFFFuLL);
    size_t pbytes = (size_t)pw * (size_t)ph * 4u;
    uint8_t *px = malloc(pbytes);
    assert(px != NULL);
    assert(ui_gpu_read_pixels(g, px, pbytes) == pbytes);
    free(px);

    // Trim readback staging + hidden target safely after fence completion.
    assert(ui_gpu_memory_status(g, mem, 8uLL) == 8uLL);
    uint64_t rb_delta = mem[2] > init_stage ? (mem[2] - init_stage) : 0uLL;
    assert(rb_delta > 0uLL);
    uint64_t tok_rb = ledger_alloc(&ledger, DOM_GPU_STAGING, rb_delta);

    WinOsSample s_live = sample_os();
    assert(ui_gpu_trim_residency(g, true) == 1uLL);
    assert(ledger_release(&ledger, tok_rb, DOM_GPU_STAGING, rb_delta));
    assert(ledger_release(&ledger, tok_target, DOM_GPU_TARGET, init_target));
    uint64_t mem_hidden[8] = {0};
    assert(ui_gpu_memory_status(g, mem_hidden, 8uLL) == 8uLL);
    assert(mem_hidden[0] == 0uLL && mem_hidden[5] > 0uLL);

    ui_gpu_release_image(g, img_id);
    assert(ledger_release(&ledger, tok_img, DOM_GPU_UPLOADED, 64uLL * 64uLL * 4uLL));
    assert(ledger_release(&ledger, tok_stage, DOM_GPU_STAGING, init_stage));
    assert(ledger_release(&ledger, tok_atlas, DOM_GPU_ATLAS, init_atlas));
    ui_gpu_destroy(g);
    bool balanced_ok = ledger_balanced(&ledger);
    assert(balanced_ok);

    if (enabled) {
        assert(!ledger_release(&ledger, tok_img, DOM_GPU_UPLOADED, 64uLL * 64uLL * 4uLL));
        assert(!ledger.valid);
    }

    uint64_t elapsed_ns = mono_ns() - t0;
    WinOsSample s_end = sample_os();
    printf("NATIVE_GAUGE_WIN trial=%u warp=%u enabled=%u elapsed_ns=%llu cpu_us=%llu "
           "ws_live=%llu priv_live=%llu ws_end=%llu priv_end=%llu "
           "peak_gpu_target=%llu peak_gpu_atlas=%llu peak_gpu_stage=%llu peak_gpu_uploaded=%llu "
           "reclaimed_bytes=%llu balanced=%u\n",
           trial_idx, env_is_warp() ? 1u : 0u, enabled ? 1u : 0u,
           (unsigned long long)elapsed_ns, (unsigned long long)(s_end.cpu_us - s0.cpu_us),
           (unsigned long long)s_live.working_set_bytes, (unsigned long long)s_live.private_bytes,
           (unsigned long long)s_end.working_set_bytes, (unsigned long long)s_end.private_bytes,
           (unsigned long long)ledger.peak_bytes[DOM_GPU_TARGET],
           (unsigned long long)ledger.peak_bytes[DOM_GPU_ATLAS],
           (unsigned long long)ledger.peak_bytes[DOM_GPU_STAGING],
           (unsigned long long)ledger.peak_bytes[DOM_GPU_UPLOADED],
           (unsigned long long)mem_hidden[5], balanced_ok ? 1u : 0u);
}

static void run_residency_and_fault_checks(void) {
    UiWinSurface surf = { .kind = UI_WIN_SURFACE_HEADLESS, .hwnd = NULL, .prefer_warp = env_is_warp() };
    UiGpu *g1 = ui_gpu_create(&surf, 640u, 480u, 1.0f);
    UiGpu *g2 = ui_gpu_create(&surf, 320u, 240u, 1.0f);
    assert(g1 != NULL && g2 != NULL);

    QuadInst q[16]; TextRun r[16]; char labels[1024]; size_t text_len = 0u;
    build_scene(q, r, labels, &text_len, 1u);
    assert(ui_gpu_render(g1, q, 16u, NULL, 0u, r, 16u, (const uint8_t *)labels, text_len,
                         NULL, 0u, NULL, 0u, NULL, 0u, 0.0f, UI_PRESENT_OFFSCREEN) > 0uLL);
    assert(ui_gpu_render(g2, q, 16u, NULL, 0u, r, 16u, (const uint8_t *)labels, text_len,
                         NULL, 0u, NULL, 0u, NULL, 0u, 0.0f, UI_PRESENT_OFFSCREEN) > 0uLL);

    uint64_t dims1 = ui_gpu_read_pixels(g1, NULL, 0uLL);
    uint32_t w1 = (uint32_t)(dims1 >> 32u), h1 = (uint32_t)(dims1 & 0xFFFFFFFFuLL);
    size_t b1 = (size_t)w1 * (size_t)h1 * 4u;
    uint8_t *px1 = malloc(b1);
    assert(px1 && ui_gpu_read_pixels(g1, px1, b1) == b1);
    free(px1);

    // 0. Busy D3D12 fence must defer residency trim (2uLL) without reclaiming active target or staging.
    uint64_t m_pre[8] = {0}, m_busy[8] = {0}, m_soft[8] = {0}, m_hid[8] = {0}, m_res[8] = {0}, m_g2[8] = {0};
    assert(ui_gpu_memory_status(g1, m_pre, 8uLL) == 8uLL);
    assert(m_pre[0] > 0uLL && m_pre[2] > 0uLL);
    assert(ui_gpu_test_fence_pending(g1, true) > 0uLL);
    assert(ui_gpu_trim_residency(g1, true) == 2uLL);
    assert(ui_gpu_memory_status(g1, m_busy, 8uLL) == 8uLL);
    assert(m_busy[0] == m_pre[0] && m_busy[2] == m_pre[2] && m_busy[4] == m_pre[4]);
    assert(m_busy[6] == m_pre[6] + 1uLL && m_busy[7] != 0uLL);
    assert(ui_gpu_test_fence_pending(g1, false) == 0uLL);

    // 1. Soft trim frees readback_buf while keeping headless target_tex.
    assert(ui_gpu_trim_residency(g1, false) == 1uLL);
    assert(ui_gpu_memory_status(g1, m_soft, 8uLL) == 8uLL);
    assert(m_soft[0] == m_pre[0] && m_soft[2] < m_pre[2] && m_soft[5] > 0uLL);

    // 2. Hidden reclaim frees target_tex on g1 without touching g2 (multi-window isolation).
    assert(ui_gpu_trim_residency(g1, true) == 1uLL);
    assert(ui_gpu_memory_status(g1, m_hid, 8uLL) == 8uLL);
    assert(ui_gpu_memory_status(g2, m_g2, 8uLL) == 8uLL);
    assert(m_hid[0] == 0uLL && m_hid[5] > m_soft[5] && m_g2[0] == 320uLL * 240uLL * 4uLL);

    // 3. Restore re-renders g1 cleanly after hidden target reclamation.
    assert(ui_gpu_render(g1, q, 16u, NULL, 0u, r, 16u, (const uint8_t *)labels, text_len,
                         NULL, 0u, NULL, 0u, NULL, 0u, 0.0f, UI_PRESENT_OFFSCREEN) > 0uLL);
    assert(ui_gpu_memory_status(g1, m_res, 8uLL) == 8uLL);
    assert(m_res[0] == m_pre[0]);

    // 4. Device-loss fault injection: trim refuses safely (0), recovery restores device_gen.
    ui_gpu_mark_device_lost(g1);
    assert(ui_gpu_trim_residency(g1, true) == 0uLL);
    assert(ui_gpu_recover_device_removed(g1));
    assert(ui_gpu_render(g1, q, 16u, NULL, 0u, r, 16u, (const uint8_t *)labels, text_len,
                         NULL, 0u, NULL, 0u, NULL, 0u, 0.0f, UI_PRESENT_OFFSCREEN) > 0uLL);
    assert(ui_gpu_trim_residency(g1, true) == 1uLL);

    ui_gpu_destroy(g1);
    ui_gpu_destroy(g2);
    puts("WIN_RESIDENCY_FAULT_AND_ISOLATION_OK");
}

static void run_shell_abi_residency_check(void) {
    const char *title = "Vein #142 Shell ABI Residency";
    uint64_t h = blood_ui_open(480uLL, 320uLL, (const uint8_t *)title, strlen(title),
                               UI_WINDOW_HEADLESS_DAEMON | UI_WINDOW_SCALE_1X);
    assert(h != 0uLL);
    QuadInst q[16]; TextRun r[16]; char labels[1024]; size_t text_len = 0u;
    build_scene(q, r, labels, &text_len, 2u);
    assert(blood_ui_present_frame(h, q, 16u, NULL, 0u, NULL, 0u, r, 16u,
                                  (const uint8_t *)labels, text_len, NULL, 0u, NULL, 0u, NULL, 0u,
                                  UI_PRESENT_OFFSCREEN, 0uLL) > 0uLL);
    uint64_t dims = blood_ui_read_pixels(h, NULL, 0uLL);
    uint32_t pw = (uint32_t)(dims >> 32u), ph = (uint32_t)(dims & 0xFFFFFFFFuLL);
    assert(pw == 480u && ph == 320u);
    size_t pbytes = (size_t)pw * (size_t)ph * 4u;
    uint8_t *px = malloc(pbytes);
    assert(px && blood_ui_read_pixels(h, px, pbytes) == pbytes);
    free(px);

    uint64_t m0[8] = {0}, m1[8] = {0}, m2[8] = {0};
    assert(blood_ui_win_memory_status(h, m0, 8uLL) == 8uLL);
    assert(m0[0] == 480uLL * 320uLL * 4uLL && m0[2] > 0uLL);
    assert(blood_ui_win_trim_residency(h, 2uLL) == 1uLL);
    assert(blood_ui_win_memory_status(h, m1, 8uLL) == 8uLL);
    assert(m1[0] == 0uLL && m1[2] < m0[2] && m1[5] > 0uLL);

    assert(blood_ui_present_frame(h, q, 16u, NULL, 0u, NULL, 0u, r, 16u,
                                  (const uint8_t *)labels, text_len, NULL, 0u, NULL, 0u, NULL, 0u,
                                  UI_PRESENT_OFFSCREEN, 0uLL) > 0uLL);
    assert(blood_ui_win_memory_status(h, m2, 8uLL) == 8uLL);
    assert(m2[0] == m0[0]);
    assert(blood_ui_close(h) == 0uLL);
    puts("WIN_SHELL_ABI_RESIDENCY_OK");
}

static unsigned long long env_u64(const char *name, unsigned long long def) {
    char buf[64] = {0};
    DWORD n = GetEnvironmentVariableA(name, buf, (DWORD)sizeof(buf));
    return (n > 0 && n < (DWORD)sizeof(buf) && buf[0] != '\0') ? strtoull(buf, NULL, 10) : def;
}

static void run_rest_trial(void) {
    unsigned long long idle_ms = env_u64("VEIN_REST_IDLE_MS", 0uLL);
    unsigned long long dwell_ms = env_u64("VEIN_REST_DWELL_MS", 2500uLL);
    unsigned long long hidden_ms = env_u64("VEIN_REST_HIDDEN_MS", 600uLL);
    char mode_buf[32] = {0};
    DWORD mode_n = GetEnvironmentVariableA("VEIN_REST_MODE", mode_buf, (DWORD)sizeof(mode_buf));
    const char *mode = (mode_n > 0 && mode_n < (DWORD)sizeof(mode_buf) && mode_buf[0] != '\0')
        ? mode_buf
        : (env_is_warp() ? "warp" : "hw");

    UiWinSurface surf = { .kind = UI_WIN_SURFACE_HEADLESS, .hwnd = NULL, .prefer_warp = (strcmp(mode, "warp") == 0) };
    UiGpu *g1 = ui_gpu_create(&surf, 960u, 680u, 1.0f);
    UiGpu *g2 = ui_gpu_create(&surf, 480u, 360u, 1.0f);
    assert(g1 != NULL && g2 != NULL);

    QuadInst q[16]; TextRun r[16]; char labels[1024]; size_t text_len = 0u;
    build_scene(q, r, labels, &text_len, 1u);
    assert(ui_gpu_render(g1, q, 16u, NULL, 0u, r, 16u, (const uint8_t *)labels, text_len,
                         NULL, 0u, NULL, 0u, NULL, 0u, 0.0f, UI_PRESENT_OFFSCREEN) > 0uLL);
    assert(ui_gpu_render(g2, q, 16u, NULL, 0u, r, 16u, (const uint8_t *)labels, text_len,
                         NULL, 0u, NULL, 0u, NULL, 0u, 0.0f, UI_PRESENT_OFFSCREEN) > 0uLL);
    uint64_t dims = ui_gpu_read_pixels(g1, NULL, 0uLL);
    size_t rb_n = (size_t)(dims >> 32u) * (size_t)(dims & 0xFFFFFFFFuLL) * 4u;
    uint8_t *px = malloc(rb_n);
    assert(px && ui_gpu_read_pixels(g1, px, rb_n) == rb_n);
    free(px);

    uint64_t m1[8] = {0}, m2[8] = {0};
    assert(ui_gpu_memory_status(g1, m1, 8uLL) == 8uLL);
    WinOsSample os_a = sample_os();
    printf("REST_PHASE phase=active mode=%s idle_ms=%llu target_bytes=%llu stage_bytes=%llu ws_bytes=%llu priv_bytes=%llu\n",
           mode, idle_ms, (unsigned long long)m1[0], (unsigned long long)m1[2],
           (unsigned long long)os_a.working_set_bytes, (unsigned long long)os_a.private_bytes);
    fflush(stdout);

    if (idle_ms > 0uLL && dwell_ms >= idle_ms) {
        Sleep((DWORD)idle_ms);
        assert(ui_gpu_trim_residency(g1, false) == 1uLL);
        if (dwell_ms > idle_ms) Sleep((DWORD)(dwell_ms - idle_ms));
    } else {
        Sleep((DWORD)dwell_ms);
    }
    assert(ui_gpu_memory_status(g1, m1, 8uLL) == 8uLL);
    WinOsSample os_i = sample_os();
    printf("REST_PHASE phase=visible_idle mode=%s idle_ms=%llu trims=%llu reclaimed=%llu target_bytes=%llu stage_bytes=%llu ws_bytes=%llu priv_bytes=%llu\n",
           mode, idle_ms, (unsigned long long)m1[4], (unsigned long long)m1[5],
           (unsigned long long)m1[0], (unsigned long long)m1[2],
           (unsigned long long)os_i.working_set_bytes, (unsigned long long)os_i.private_bytes);
    fflush(stdout);

    assert(ui_gpu_trim_residency(g1, true) == 1uLL);
    assert(ui_gpu_memory_status(g1, m1, 8uLL) == 8uLL);
    assert(ui_gpu_memory_status(g2, m2, 8uLL) == 8uLL);
    assert(m1[0] == 0uLL && m2[0] > 0uLL);
    Sleep((DWORD)hidden_ms);
    WinOsSample os_h = sample_os();
    printf("REST_PHASE phase=hidden mode=%s idle_ms=%llu target_bytes=%llu stage_bytes=%llu reclaimed=%llu ws_bytes=%llu priv_bytes=%llu\n",
           mode, idle_ms, (unsigned long long)m1[0], (unsigned long long)m1[2], (unsigned long long)m1[5],
           (unsigned long long)os_h.working_set_bytes, (unsigned long long)os_h.private_bytes);
    fflush(stdout);

    uint64_t r0 = mono_ns();
    assert(ui_gpu_render(g1, q, 16u, NULL, 0u, r, 16u, (const uint8_t *)labels, text_len,
                         NULL, 0u, NULL, 0u, NULL, 0u, 0.0f, UI_PRESENT_OFFSCREEN) > 0uLL);
    uint64_t restore_ns = mono_ns() - r0;
    assert(ui_gpu_memory_status(g1, m1, 8uLL) == 8uLL && m1[0] > 0uLL);
    WinOsSample os_r = sample_os();
    printf("REST_PHASE phase=restored mode=%s idle_ms=%llu restore_ns=%llu target_bytes=%llu stage_bytes=%llu ws_bytes=%llu priv_bytes=%llu\n",
           mode, idle_ms, (unsigned long long)restore_ns, (unsigned long long)m1[0], (unsigned long long)m1[2],
           (unsigned long long)os_r.working_set_bytes, (unsigned long long)os_r.private_bytes);
    fflush(stdout);

    ui_gpu_destroy(g1);
    ui_gpu_destroy(g2);
    printf("REST_TRIAL_OK mode=%s idle_ms=%llu restore_ns=%llu leaked=unmeasured\n",
           mode, idle_ms, (unsigned long long)restore_ns);
}

int main(int argc, char **argv) {
    if (argc >= 2 && strcmp(argv[1], "--rest-trial") == 0) {
        run_rest_trial();
        return 0;
    }
    const bool modes[6] = { false, true, true, false, false, true };
    for (unsigned i = 0u; i < 6u; i++) {
        run_gauge_trial(i + 1u, modes[i]);
    }
    run_residency_and_fault_checks();
    run_shell_abi_residency_check();
    puts("WIN_NATIVE_GAUGE_OK");
    return 0;
}
