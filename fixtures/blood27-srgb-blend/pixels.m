#import <Foundation/Foundation.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "pkg/ui/mac/ui_abi.h"

enum { W = 128, H = 64, Srgb = 128, Overlay = 4 };
static float decode(int x) {
    float v = x / 255.0f;
    return v <= .04045f ? v / 12.92f : powf((v + .055f) / 1.055f, 2.4f);
}
static QuadInst quad(float x, float w, int gray, float alpha, uint32_t flags) {
    QuadInst q = {0};
    q.rect = (blood_f32x4){x, 0, w, H};
    float p = decode(gray) * alpha;
    q.fill = (blood_f16x4){p, p, p, alpha};
    q.flags = flags;
    return q;
}
static bool render(UiMetal *m, QuadInst *q, int n, uint8_t *px) {
    return ui_metal_render(m, q, n, NULL, 0, NULL, 0, NULL, 0, NULL, 0, false, 0) &&
        ui_metal_read_pixels(m, px, W * H * 4) == W * H * 4;
}
static bool equal_at(uint8_t *p, int x, int expected) {
    uint8_t *a = p + (30*W + x)*4;
    return abs(a[0]-expected) <= 1 && abs(a[1]-expected) <= 1 &&
        abs(a[2]-expected) <= 1 && a[3] == 255;
}
int main(void) {
    @autoreleasepool {
        UiMetal *m = ui_metal_create(NULL, W, H, 1.0f, true);
        if (!m) return 1;
        uint8_t pixels[W*H*4], control[W*H*4];
        QuadInst q[4] = {quad(0,64,38,1,0), quad(64,64,255,1,0),
            quad(0,W,0,.8,Overlay), quad(0,W,255,.2,Overlay|Srgb)};
        if (!render(m,q,3,control) || !equal_at(control,30,13) || !equal_at(control,90,124)) return 2;
        q[2].flags |= Srgb;
        if (!render(m,q,3,pixels) || !equal_at(pixels,30,8) || !equal_at(pixels,90,51)) return 3;
        // Same shader and draw run: subsequent translucent quad reads the first's actual result.
        if (!render(m,q,4,pixels) || !equal_at(pixels,30,57) || !equal_at(pixels,90,92)) return 4;
        q[2].flags &= ~Srgb;
        if (!render(m,q,3,pixels) || memcmp(control,pixels,sizeof(control))) return 5;
        // Normal (non-overlay) flagged colored controls share the exact same path.
        q[2] = quad(0,W,200,.4,Srgb);
        if (!render(m,q,3,pixels) || !equal_at(pixels,30,103) || !equal_at(pixels,90,233)) return 6;
        // An unflagged quad in the same band must still paint after the encoded one.
        q[3] = quad(0,64,90,1,0);
        if (!render(m,q,4,pixels) || !equal_at(pixels,30,90) || !equal_at(pixels,90,233)) return 7;
        // Nonopaque destination: no promised sRGB path; retain exact legacy output.
        q[0] = quad(0,64,38,.5,0); q[1] = quad(64,64,255,.5,0);
        q[2] = quad(0,W,0,.8,Overlay);
        if (!render(m,q,3,control)) return 8;
        q[2].flags |= Srgb;
        if (!render(m,q,3,pixels) || memcmp(control,pixels,sizeof(control))) return 9;
        ui_metal_destroy(m);
        puts("srgb_blend=ok legacy=ok ordering=ok nonopaque=linear");
    }
    return 0;
}
