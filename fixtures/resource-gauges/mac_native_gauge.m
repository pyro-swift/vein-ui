// Native Mac #140 resource gauge diagnostic: separates CPU CGContext/CGImage backing,
// Metal IOSurface/atlas/staging/targets, and OS RSS vs ri_phys_footprint vs GPU UMA.
// Headless requires a Metal device. --onscreen additionally opens one owned CPU NSWindow.
#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <CoreGraphics/CoreGraphics.h>
#include "ui_abi.h"
// The disposable instrumented renderer calls this after clearing its owner slots,
// immediately before freeing the renderer. No hook ships in Blood or Vein.
static void gauge_owner_retired(UiMetal *);
#include "flight.h"
#include "gauge_renderer.m"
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

// Read allocation sizes from these actual Metal owner slots. The image alias in
// images[] and image_ring[][] is deliberately counted once in our single-upload fixture.
typedef struct {
    uint64_t glyph, color, icon, staging, target, uploaded;
    uint64_t label_keys, coretext_lines, glyph_cache, instance_buffers, pending_slots;
} GaugeOwners;

static GaugeOwners owned(UiMetal *m) {
    GaugeOwners o = {
        .glyph=m->atlas_tex.allocatedSize, .color=m->color_atlas_tex.allocatedSize,
        .icon=m->icon_atlas_tex.allocatedSize, .target=m->offscreen_tex.allocatedSize,
        .uploaded=m->images[0].allocatedSize,
        .glyph_cache=m->cp_glyphs ? (size_t)CP_GLYPH_SETS * CP_GLYPH_WAYS * sizeof(CpGlyphEntry) : 0
    };
    for (unsigned i=0; i<RING_COUNT; i++) {
        o.staging += m->glyph_stage[i].allocatedSize + m->icon_stage[i].allocatedSize;
        const InstanceSlot *slot=&m->slots[i];
        o.instance_buffers+=slot->quads.buffer.allocatedSize + slot->tris.buffer.allocatedSize
            + slot->glyphs.buffer.allocatedSize + slot->icons.buffer.allocatedSize
            + slot->clips.buffer.allocatedSize + slot->strokes.buffer.allocatedSize
            + slot->images.buffer.allocatedSize;
        // A busy command group is an ownership witness, not additional bytes.
        if (m->slot_done[i] && dispatch_group_wait(m->slot_done[i], DISPATCH_TIME_NOW)!=0)
            o.pending_slots++;
    }
    for (unsigned i=0; i<LABEL_SETS; i++) for (unsigned j=0; j<LABEL_WAYS; j++) {
        const Label *l=&m->labels[i][j];
        if (l->bytes) o.label_keys+=l->cap;
        o.coretext_lines+=(l->line!=NULL)+(l->trunc!=NULL);
    }
    return o;
}

// Only active while this fixture destroys its own renderer on this thread.
static UiMetal *closing;
static unsigned retired;
static void gauge_owner_retired(UiMetal *m) {
    if (m != closing) return;
    const GaugeOwners o=owned(m);
    assert(!o.glyph && !o.color && !o.icon && !o.target && !o.uploaded && !o.staging);
    assert(!o.label_keys && !o.coretext_lines && !o.glyph_cache && !o.instance_buffers);
    retired++;
}

static void run_headless_pair_trial(unsigned trial_idx, bool enabled) {
    flight_begin(enabled);
    const OsSample before=sample_os();
    UiMetal *m=ui_metal_create(NULL,960,680,2.0f,true);
    assert(m);
    // This workload has not yet drawn text; lazy atlases cannot be charged here.
    if (enabled) assert(!m->atlas_tex && !m->color_atlas_tex);
    uint8_t rgba[64*64*4]={0};
    const uint32_t image=ui_metal_upload_image(m,0,rgba,sizeof rgba,64,64);
    assert(image==1);
    QuadInst q[16]; TextRun r[16]; char labels[1024]; size_t len=0;
    for (unsigned i=0;i<12;i++) {
        build_scene_packet(q,r,labels,&len,i);
        assert(ui_metal_render_frame(m,q,16,NULL,0,NULL,0,r,16,(uint8_t*)labels,len,
               NULL,0,NULL,0,NULL,0,0,UI_METAL_FRAME_OFFSCREEN)>0);
    }
    const GaugeOwners a=enabled ? owned(m) : (GaugeOwners){0};
    const uint64_t uma=m->device.hasUnifiedMemory;
    const uint64_t pw=m->offscreen_tex.width, ph=m->offscreen_tex.height;
    assert(pw==1920 && ph==1360);
    if (enabled) assert(a.glyph && a.target && a.uploaded && !a.color && a.instance_buffers);
    const OsSample live=sample_os();
    ui_metal_release_image(m,image);
    if (enabled) {
        assert(!m->images[0]);
        for (unsigned i=0;i<RING_COUNT;i++) assert(!m->image_ring[0][i]);
    }
    const unsigned prior=retired;
    closing=enabled ? m : NULL;
    ui_metal_destroy(m);
    closing=NULL;
    assert(retired-prior==(unsigned)enabled);
    const OsSample end=sample_os();
    flight_end(trial_idx,enabled);
    printf("NATIVE_GAUGE_HEADLESS trial=%u enabled=%u elapsed_ns=%llu cpu_us=%llu "
           "rss_live=%llu footprint_live=%llu rss_end=%llu footprint_end=%llu "
           "uma=%llu width_px=%llu height_px=%llu scale_milli=2000 gpu_resident_known=0 drawable_bytes_known=0 "
           "glyph_alloc=%llu color_alloc=%llu icon_alloc=%llu staging_alloc=%llu "
           "target_alloc=%llu image_alloc=%llu label_key_capacity=%llu "
           "line_refs=%llu glyph_cache_capacity=%llu instance_alloc=%llu pending_slots=%llu close_witness=%u\n",
           trial_idx,enabled,end.ts_ns-before.ts_ns,end.cpu_us-before.cpu_us,
           live.rss_bytes,live.phys_footprint_bytes,end.rss_bytes,end.phys_footprint_bytes,
           uma,pw,ph,a.glyph,a.color,a.icon,a.staging,a.target,a.uploaded,a.label_keys,
           a.coretext_lines,a.glyph_cache,a.instance_buffers,a.pending_slots,retired-prior);
}

// Numeric phase records for one owned CPU window. A closed handle is invalid:
// inspect balanced native counters immediately before disposal, then verify the
// handle refuses further observation. Never fabricate a post-close byte reading.
static void run_onscreen_probe(void) {
    assert(setenv("BLOOD_UI_MAC_CPU_RASTER","1",1)==0);
    const char *title="Vein resource gauge";
    const uint64_t h=blood_ui_open(960,680,(const uint8_t*)title,strlen(title),
                   UI_WINDOW_STANDARD|UI_WINDOW_START_HIDDEN|UI_WINDOW_NO_KEY);
    assert(h);
    const OsSample start=sample_os();
    QuadInst q[16]; TextRun r[16]; char labels[1024]; size_t len=0;
    build_scene_packet(q,r,labels,&len,0);
    uint64_t live_generation=0, hidden_generation=0, live_acquires=0;
    for (unsigned phase=0;phase<5;phase++) {
        if (phase==0 || phase==3) {
            assert(blood_ui_set_visible(h,1)==0); // fresh paint required before reveal
            assert(blood_ui_present_frame(h,q,16,NULL,0,NULL,0,r,16,(uint8_t*)labels,len,
                       NULL,0,NULL,0,NULL,0,2,0)>0);
        } else if (phase==2 || phase==4) {
            assert(blood_ui_set_visible(h,0)==1);
        }
        HostEvent events[16];
        (void)blood_ui_poll(h,30,events,16);
        uint64_t mem[6],state[9];
        assert(blood_mac_cpu_memory_status(h,mem,6)==6);
        assert(blood_mac_cpu_raster_status(h,state,9)==9);
        if (phase==0 || phase==1 || phase==3) {
            assert(mem[0]>0 && mem[1]>0 && mem[3]==mem[4]+1 && state[5] && state[6]);
            if (phase==0) { live_generation=state[3]; live_acquires=mem[3]; }
            if (phase==1) assert(live_generation==state[3] && live_acquires==mem[3]);
            if (phase==3) assert(state[3]>=hidden_generation && mem[3]==live_acquires+1);
        } else {
            assert(!mem[0] && !mem[1] && mem[3]==mem[4]);
            if (phase==2) { hidden_generation=state[3]; assert(hidden_generation>live_generation); }
        }
        if (phase==4) {
            assert(blood_ui_close(h)==0);
            uint64_t unused[9];
            assert(!blood_mac_cpu_memory_status(h,unused,6) && !blood_mac_cpu_raster_status(h,unused,9));
        }
        const OsSample now=sample_os();
        printf("NATIVE_GAUGE_CPU phase=%u owner=1 generation=%llu elapsed_ns=%llu "
               "cpu_us=%llu rss=%llu footprint=%llu width_px=%llu height_px=%llu "
               "ctx_span=%llu image_span=%llu acquired=%llu retired=%llu handle_live=%u\n",
               phase,state[3],now.ts_ns-start.ts_ns,now.cpu_us-start.cpu_us,now.rss_bytes,
               now.phys_footprint_bytes,state[5],state[6],mem[0],mem[1],mem[3],mem[4],phase!=4);
    }
}

int main(int argc,char **argv) {
    @autoreleasepool {
        const bool onscreen=argc==2 && !strcmp(argv[1],"--onscreen");
        assert(argc==1||onscreen);
        const bool modes[6]={false,true,true,false,false,true};
        for (unsigned i=0;i<6;i++) @autoreleasepool {run_headless_pair_trial(i+1,modes[i]);}
        if (onscreen) run_onscreen_probe();
        puts("MAC_NATIVE_GAUGE_OK");
    }
    return 0;
}
