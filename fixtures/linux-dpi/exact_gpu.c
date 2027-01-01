// Use the same wgpu resize and draw functions as a configured Wayland target.
// The offscreen texture permits readback without a window or display receipt.
#include "ui_linux.h"
#include "wayland_buffer_plan.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>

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
        free(pixels);
        printf("PASS density=%u/120 zoom=1250 logical16=%ux%u target=%ux%u full coverage\n",
               density[i], p.w16, p.h16, w, h);
    }
    ui_gpu_resize(gpu, 101, 103, 2);
    assert(ui_gpu_read_pixels(gpu, NULL, 0) == ((202ull << 32) | 206u));
    ui_gpu_destroy(gpu);
    puts("PASS legacy resize clears exact target");
}
