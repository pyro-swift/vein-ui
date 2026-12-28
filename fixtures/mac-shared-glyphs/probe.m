// Isolated test fixture for optional Shared glyph path; no AppKit window.
#define UI_METAL_TEST 1
#import "metal_mac.m"
#include <assert.h>

static const char *texts[]={"Hello", "Hello QZ", "Hello QZ", "Hello \xF0\x9F\x98\x80", "\xF0\x9F\x98\x80"};
enum { Steps=5, W=320, H=160, Scale=2, PixelBytes=W*H*Scale*Scale*4 };

static void exact_idle_permits(UiMetal*m) {
    uint32_t held=0;
    while(held<RING_COUNT&&dispatch_semaphore_wait(m->inflight,DISPATCH_TIME_NOW)==0)held++;
    assert(held==RING_COUNT);
    while(held>0){held--;dispatch_semaphore_signal(m->inflight);}
}

static void scene(UiMetal*m,int step,uint8_t *pixels) {
    TextRun r={0};
    float size=step==4?100.0:24.0;
    r.rect=(blood_f32x4){4,4,300,152};
    r.size_milli=(uint32_t)(size*16);
    r.rgba[0]=r.rgba[1]=r.rgba[2]=r.rgba[3]=255;
    r.byte_len=(uint32_t)strlen(texts[step]);
    assert(ui_metal_render(m,NULL,0,&r,1,(const uint8_t*)texts[step],r.byte_len,NULL,0,NULL,0,false,0)>0);
    assert(ui_metal_read_pixels(m,pixels,PixelBytes)==PixelBytes);
}

static void run(bool shared,uint8_t **ref) {
    if(shared)setenv("BLOOD_UI_METAL_SHARED_GLYPH","1",1);
    else unsetenv("BLOOD_UI_METAL_SHARED_GLYPH");
    UiMetal*m=ui_metal_create(NULL,W,H,Scale,true);assert(m&&m->shared_glyph_uploads==shared);
    uint8_t *pixels=malloc(PixelBytes);assert(pixels);
    for(int i=0;i<Steps;i++){
        // Deterministic busy permit: existing GPU replay/submit owns this
        // same permit. No fabricated paint; the real new-glyph frame renders.
        bool forced_busy=(i==1);
        if(forced_busy){
            assert(dispatch_semaphore_wait(m->inflight,DISPATCH_TIME_NOW)==0);
            if(shared){
                // Emulate this frame's own permit while the real extra permit
                // is reserved. The helper must refuse and return partial permits.
                bool mono=false, color=false;
                assert(dispatch_semaphore_wait(m->inflight,DISPATCH_TIME_NOW)==0);
                assert(!try_shared_glyph_writes(m,0,&mono,&color));
                assert(!mono&&!color);
                assert(dispatch_semaphore_wait(m->inflight,DISPATCH_TIME_NOW)==0);
                dispatch_semaphore_signal(m->inflight);
                dispatch_semaphore_signal(m->inflight);
            }
        }
        if(i==2)ui_metal_test_mark_atlas_other(m);
        fprintf(stderr,"FOCUSED mode=%s step=%d busy=%d reset=%d\n",shared?"shared":"default",i,forced_busy,i==2);
        uint64_t before=ui_metal_test_glyph_uploads(m);
        scene(m,i,pixels);
        if(i==1)assert(ui_metal_test_glyph_uploads(m)>before);
        if(forced_busy)dispatch_semaphore_signal(m->inflight);
        exact_idle_permits(m);
        if(!ref[i]){ref[i]=malloc(PixelBytes);assert(ref[i]);memcpy(ref[i],pixels,PixelBytes);}
        else assert(memcmp(ref[i],pixels,PixelBytes)==0);
        assert(m->atlas_tex&&m->atlas_tex.storageMode==(shared?MTLStorageModeShared:MTLStorageModePrivate));
        assert(!m->atlas_needs_clear);
        if(i==3){assert(m->color_atlas_tex&&m->color_atlas_tex.storageMode==(shared?MTLStorageModeShared:MTLStorageModePrivate));assert(!m->color_atlas_needs_clear);}
        if(i==4)assert(m->large_glyph_count>0);
        // Pixel identity includes the actual color emoji and oversized fallback.
    }
    assert(ui_metal_dropped_frames(m)==0);free(pixels);ui_metal_destroy(m);
}
int main(void){
    @autoreleasepool {
        uint8_t *ref[Steps]={0};
        run(false,ref);run(true,ref);
        for(int i=0;i<Steps;i++)free(ref[i]);
        puts("GLYPH_FOCUSED_OK exact_pixels forced_busy_permits atlas_reset color_lazy dedicated_large");
    }
    return 0;
}
