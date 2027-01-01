// Use the same wgpu resize and draw functions as a configured Wayland target.
// The offscreen texture permits readback without a window or display receipt.
#include "ui_linux.h"
#include "wayland_buffer_plan.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static size_t text_pixels(UiGpu *gpu, const UiWlProjection *p, uint8_t *pixels, size_t bytes) {
    const uint8_t label[] = "Wi 42";
    TextRun run = {0};
    run.rect = (blood_f32x4){2, 2, (float)p->w16/16 - 4, 32};
    run.byte_len = sizeof(label)-1;
    run.size_milli = 13*16; // pinned .22 Linux text ABI
    memset(run.rgba, 255, sizeof(run.rgba));
    assert(ui_gpu_render(gpu, NULL, 0, &run, 1, label, run.byte_len, NULL, 0, NULL, 0, NULL, 0, 0));
    assert(ui_gpu_read_pixels(gpu, pixels, bytes) == bytes);
    size_t ink = 0;
    for (size_t i = 0; i < bytes; i += 4)
        if (pixels[i] > 128 && pixels[i+1] > 128 && pixels[i+2] > 128) ++ink;
    assert(ink > 10 && ink < bytes/16);
    return ink;
}

static void compare_text(UiGpu *gpu, UiWlProjection p, uint8_t *pixels, size_t bytes) {
    size_t ink = text_pixels(gpu, &p, pixels, bytes);
    uint8_t *control = malloc(bytes);
    assert(control);
    assert(text_pixels(gpu, &p, control, bytes) == ink && !memcmp(pixels, control, bytes));
    UiGpu *fresh = ui_gpu_create(NULL, 101, 103, p.effective);
    assert(fresh);
    ui_gpu_resize_exact(fresh, p.w16, p.h16, p.effective, p.buffer.width_px, p.buffer.height_px);
    assert(text_pixels(fresh, &p, control, bytes) == ink && !memcmp(pixels, control, bytes));
    ui_gpu_destroy(fresh);
    free(control);
    printf("PASS text effective=%.4f ink=%zu repeat and fresh match\n", (double)p.effective, ink);
}

int main(void) {
    UiGpu *gpu = ui_gpu_create(NULL, 101, 103, 1);
    assert(gpu);
    const uint32_t density[] = {120, 150, 180, 210, 240, 360, 120};
    for (size_t i = 0; i < sizeof(density)/sizeof(*density); ++i) {
        UiWlProjection p;
        assert(ui_wl_project(101, 103, density[i], 1250, ui_gpu_max_dim(gpu), &p));
        uint32_t w = p.buffer.width_px, h = p.buffer.height_px;
        ui_gpu_resize_exact(gpu, p.w16, p.h16, p.effective, w, h);
        assert(ui_gpu_read_pixels(gpu, NULL, 0) == (((uint64_t)w << 32) | h));
        QuadInst q = {0};
        q.rect = (blood_f32x4){0, 0, (float)p.w16/16, (float)p.h16/16};
        q.fill = (blood_f16x4){0, 1, 0, 1};
        assert(ui_gpu_render(gpu, &q, 1, NULL, 0, NULL, 0, NULL, 0, NULL, 0, NULL, 0, 0));
        size_t size = (size_t)w*h*4;
        uint8_t *pixels = malloc(size);
        assert(pixels && ui_gpu_read_pixels(gpu, pixels, size) == size);
        for (size_t j = 0; j < size; j += 4)
            assert(pixels[j+1] > 240 && pixels[j] < 15 && pixels[j+2] < 15);
        compare_text(gpu, p, pixels, size);
        if (density[i] == 150) {
            // Preserve the target extent while changing logical font scale.
            const uint32_t zooms[] = {750, 1600, 1250};
            for (size_t j = 0; j < sizeof(zooms)/sizeof(*zooms); ++j) {
                assert(ui_wl_project(101, 103, density[i], zooms[j], ui_gpu_max_dim(gpu), &p));
                assert(w == p.buffer.width_px && h == p.buffer.height_px);
                ui_gpu_resize_exact(gpu, p.w16, p.h16, p.effective, w, h);
                compare_text(gpu, p, pixels, size);
            }
        }
        free(pixels);
        printf("PASS density=%u/120 zoom=1250 logical16=%ux%u target=%ux%u full coverage\n",
               density[i], p.w16, p.h16, w, h);
    }
    ui_gpu_resize(gpu, 101, 103, 2);
    assert(ui_gpu_read_pixels(gpu, NULL, 0) == ((202ull << 32) | 206u));
    ui_gpu_destroy(gpu);
    puts("PASS legacy resize clears exact target");
}
