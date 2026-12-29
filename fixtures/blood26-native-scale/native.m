#import <AppKit/AppKit.h>
#import <QuartzCore/CAMetalLayer.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>

static NSView *metal_view(NSView *view) {
    if ([view.layer isKindOfClass:CAMetalLayer.class]) return view;
    for (NSView *child in view.subviews) {
        NSView *found = metal_view(child);
        if (found) return found;
    }
    return nil;
}

// Test-only observer of the fixture process's own hidden window. No input,
// screen configuration or compositor state changes.
uint64_t vein_owned_scale_geometry(uint64_t zoom_milli, uint64_t read_w, uint64_t read_h) {
    @autoreleasepool {
        for (NSWindow *window in NSApp.windows) {
            if (![window.title isEqualToString:@"Vein owned hidden DPI fixture"]) continue;
            NSView *view = metal_view(window.contentView);
            CAMetalLayer *layer = (CAMetalLayer *)view.layer;
            if (!view || !layer.device || window.isVisible || window.isKeyWindow) return 0;
            NSRect backing = [view convertRectToBacking:view.bounds];
            CGSize drawable = layer.drawableSize;
            double zoom = (double)zoom_milli / 1000.0;
            double density = window.backingScaleFactor;
            if (!(density > 0.0) || !(zoom > 0.0) ||
                drawable.width != round(backing.size.width) || drawable.height != round(backing.size.height)) return 0;
            fprintf(stderr,
                    "SCALE_GEOMETRY zoom=%llu backing=%.6f logical=%.6fx%.6f target=%.0fx%.0f readback=%llux%llu hidden=1\n",
                    (unsigned long long)zoom_milli, density,
                    view.bounds.size.width / zoom, view.bounds.size.height / zoom,
                    drawable.width, drawable.height,
                    (unsigned long long)read_w, (unsigned long long)read_h);
            return (uint64_t)drawable.width == read_w && (uint64_t)drawable.height == read_h ? 1 : 2;
        }
    }
    return 0;
}

// An unchanged backing-properties callback (including a color-only notification)
// must not introduce a scale epoch on this owned hidden native view.
uint64_t vein_owned_backing_notify(void) {
    @autoreleasepool {
        for (NSWindow *w in NSApp.windows) {
            if (![w.title isEqualToString:@"Vein owned hidden DPI fixture"]) continue;
            NSView *view = metal_view(w.contentView);
            if (!view || w.isVisible || w.isKeyWindow) return 0;
            [view viewDidChangeBackingProperties];
            return 1;
        }
    }
    return 0;
}
