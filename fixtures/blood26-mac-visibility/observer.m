#import <AppKit/AppKit.h>
#import <QuartzCore/CAMetalLayer.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

extern void *blood_mac_nswindow(uint64_t host);
uint64_t vein_visibility_ready(uint64_t step, uint64_t first, uint64_t second, uint64_t panel);
void vein_visibility_advance(uint64_t step, uint64_t first, uint64_t second);

// Match the replay phases in main.blood. Startup and shutdown run only in Blood.
enum {
    Shown = 1, Covered = 2, Minimized = 3, WithPanel = 4, AppHidden = 5,
    AppRestored = 6, PanelHidden = 7, Removed = 8, Replaced = 9
};

// Queue just the generation associated with a real notification. Deliver it
// to the fixture only after a fresh lifetime has reused the same key.
static id minimizeObserver;
static uint64_t delayedMinimize;
uint64_t vein_visibility_delayed_minimize(void);

uint64_t vein_visibility_delayed_minimize(void) {
    fprintf(stderr, "AppKit delayed didMiniaturize=%d\n", delayedMinimize != 0);
    return delayedMinimize;
}

static NSWindow *owned(uint64_t handle) {
    NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(handle);
    if (!window || ![window.title isEqualToString:@"Vein visibility"]) abort();
    return window;
}

static BOOL metal_view(NSView *view) {
    if ([view.layer isKindOfClass:CAMetalLayer.class]) return ((CAMetalLayer *)view.layer).device != nil;
    for (NSView *child in view.subviews) if (metal_view(child)) return YES;
    return NO;
}

static void report(uint64_t step, const char *name, NSWindow *window) {
    if (!metal_view(window.contentView)) abort();
    fprintf(stderr, "AppKit step=%llu %s scale=%.2f key=%d visible=%d mini=%d appHidden=%d unoccluded=%d\n",
        step, name, window.backingScaleFactor, window.isKeyWindow, window.isVisible, window.isMiniaturized,
        NSApp.isHidden, !!(window.occlusionState & NSWindowOcclusionStateVisible));
}

// Wait for real native state, independent of the observation under test.
// Returning zero lets Runner service another turn without repeating an action.
uint64_t vein_visibility_ready(uint64_t step, uint64_t first, uint64_t second, uint64_t panel) {
    if (step < Shown || step > Replaced) abort();
    @autoreleasepool {
        NSWindow *a = first ? owned(first) : nil, *b = owned(second);
        NSWindow *p = panel ? owned(panel) : nil;
        if (p && (![p isKindOfClass:NSPanel.class] || p.isKeyWindow)) abort();
        if (step == AppHidden) {
            if (!NSApp.isHidden || a.isVisible || b.isVisible || p.isVisible) return 0;
        } else {
            if (NSApp.isHidden || !b.isVisible || b.isMiniaturized) return 0;
            if (step == Minimized) {
                if (!a.isMiniaturized || !b.isKeyWindow || !delayedMinimize) return 0;
            } else if (a && (!a.isVisible || a.isMiniaturized)) return 0;
            if (step == Covered && (!b.isKeyWindow || a.isKeyWindow || (a.occlusionState & NSWindowOcclusionStateVisible))) return 0;
            if (p && p.isVisible != (step != PanelHidden)) return 0;
        }
        if (a) report(step, "A", a);
        report(step, "B", b);
        if (p) report(step, "P", p);
        return 1;
    }
}

void vein_visibility_advance(uint64_t step, uint64_t first, uint64_t second) {
    @autoreleasepool {
        switch (step) {
            case Shown:
                [owned(first) center];
                [owned(second) center];
                [owned(second) makeKeyAndOrderFront:nil];
                break;
            case Covered:
                minimizeObserver = [NSNotificationCenter.defaultCenter
                    addObserverForName:NSWindowDidMiniaturizeNotification object:owned(first) queue:nil
                    usingBlock:^(__unused NSNotification *note) { delayedMinimize = first; }];
                [owned(first) miniaturize:nil];
                break;
            case Minimized:
                [NSNotificationCenter.defaultCenter removeObserver:minimizeObserver];
                minimizeObserver = nil;
                [owned(first) deminiaturize:nil];
                break;
            case WithPanel: [NSApp hide:nil]; break;
            case AppHidden: [NSApp unhide:nil]; break;
            case AppRestored:
            case PanelHidden:
            case Removed:
                // Runner declares the panel change, removal and replacement.
                break;
            default:
                // Replaced ends the replay and has no next phase.
                abort();
        }
    }
}
