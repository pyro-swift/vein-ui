// Test-only hooks in a disposable copy of the existing Mac painter.
// Only the owned, single-window text grid below can request a clip.
#pragma once
typedef struct {
    CGRect bounds;
    uint64_t copied, cleared, raster, partial;
} DamageTrial;
extern DamageTrial trial;

static inline CGRect cell_bounds(const TextRun *run) {
    CGRect box=ui_cpu_rect(run->rect);
    if(!ui_cpu_zero4(run->clip)) box=CGRectIntersection(box,ui_cpu_rect(run->clip));
    return box;
}

static inline bool replay_cell(const TextRun *run) {
    return CGRectIsNull(trial.bounds)||CGRectIntersectsRect(trial.bounds,cell_bounds(run));
}

static inline void begin_damage(UiCpuSurface *s, CGContextRef dest, double scale,
                                uint32_t w, uint32_t h, bool text_only) {
    trial.raster++;
    const size_t stride=CGBitmapContextGetBytesPerRow(dest);
    const size_t bytes=stride*CGBitmapContextGetHeight(dest);
    if(!text_only||!s->retained||!s->image||s->effective_scale!=scale||
       s->logical_w!=w||s->logical_h!=h||s->last_result!=UI_CPU_ACCEPTED||
       CGBitmapContextGetBytesPerRow(s->retained)!=stride||
       CGRectIsNull(trial.bounds)||CGRectIsEmpty(trial.bounds)){
        trial.bounds=CGRectNull;
        trial.cleared+=bytes;
        return;
    }
    // The installed image is immutable. Copy all pixels to a fresh bitmap.
    memcpy(CGBitmapContextGetData(dest),CGBitmapContextGetData(s->retained),bytes);
    trial.copied+=bytes;
    CGRect pixels=CGRectIntegral(CGContextConvertRectToDeviceSpace(dest,trial.bounds));
    pixels=CGRectIntersection(pixels,CGRectMake(0,0,CGBitmapContextGetWidth(dest),
                                                  CGBitmapContextGetHeight(dest)));
    trial.bounds=CGContextConvertRectToUserSpace(dest,pixels);
    CGContextClipToRect(dest,trial.bounds);
    trial.cleared+=(uint64_t)pixels.size.width*(uint64_t)pixels.size.height*4;
    trial.partial++;
}
