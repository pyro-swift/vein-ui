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
// Read the actual base target, not a nominal theme color. Every grayscale byte
// appears in each channel; exact encoded results distinguish fetch/store rounding.
static bool exact_blend_matrix(void) {
    enum { Side = 256 };
    UiMetal *m = ui_metal_create(NULL, Side, H, 1.0f, true);
    if (!m) return false;
    uint8_t base[Side*H*4], out[Side*H*4];
    QuadInst q[Side+1];
    for (int x=0; x<Side; x++) {
        q[x] = quad(x,1,x,1,0);
        q[x].fill = (blood_f16x4){decode(x),decode((x+85)%256),decode(255-x),1};
    }
    if (!ui_metal_render(m,q,Side,NULL,0,NULL,0,NULL,0,NULL,0,false,0) ||
        ui_metal_read_pixels(m,base,sizeof(base)) != sizeof(base)) {
        ui_metal_destroy(m); return false;
    }
    bool ok = true;
    for (int color=0; ok && color<3; color++) {
        const int fg[3] = {color*100, ((color+1)%3)*100, ((color+2)%3)*100};
        for (int ai=1; ok && ai<=4; ai++) {
            float alpha = ai*.2f;
            q[Side] = quad(0,Side,0,alpha,Overlay|Srgb);
            q[Side].fill = (blood_f16x4){decode(fg[2])*alpha,decode(fg[1])*alpha,decode(fg[0])*alpha,alpha};
            ok = ui_metal_render(m,q,Side+1,NULL,0,NULL,0,NULL,0,NULL,0,false,0) &&
                ui_metal_read_pixels(m,out,sizeof(out)) == sizeof(out);
            for (int x=0; ok && x<Side; x++) {
                const uint8_t *b = base+(30*Side+x)*4;
                const uint8_t *a = out+(30*Side+x)*4;
                for (int c=0; c<3; c++) {
                    int expected = (int)floorf(b[c]*(1.0f-alpha)+fg[c]*alpha+.5f);
                    if (a[c] != expected) {
                        fprintf(stderr,"blend matrix x=%d base=%u fg=%d alpha=%.1f got=%u wanted=%d\n",x,b[c],fg[c],alpha,a[c],expected);
                        ok=false;
                    }
                }
                ok = ok && a[3]==255;
            }
        }
    }
    ui_metal_destroy(m);
    return ok;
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
        if (!exact_blend_matrix()) return 10;
        puts("srgb_blend=ok legacy=ok ordering=ok nonopaque=linear");
    }
    return 0;
}
