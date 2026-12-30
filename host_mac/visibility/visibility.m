#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

// Blood pkg/ui/mac/ui_abi.h and ui_host_abi_gen.h. Native references are
// scoped to the current autorelease pool. Always use the complete handle.
extern void *blood_mac_nswindow(uint64_t host);
extern uint64_t blood_ui_post_event(uint64_t host, uint64_t kind, uint64_t mods, int64_t a, int64_t b);
uint8_t vein_mac_window_visibility(uint64_t host);
uint8_t vein_mac_arm_restore(uint64_t host);

static BOOL shown(NSWindow *w) {
    return w.visible && !w.miniaturized && !(NSApp.hidden && w.canHide);
}

uint8_t vein_mac_window_visibility(uint64_t host) {
    if (!host || !NSThread.isMainThread || !NSApp) return 2;
    @autoreleasepool {
        NSWindow *w = (__bridge NSWindow *)blood_mac_nswindow(host);
        return w ? shown(w) : 2;
    }
}

// One hidden window owns one sleep observer. The observer schedules no work
// and holds no window. A fully covered order-in can leave occlusion unchanged.
static char restoreKey;
@interface VeinRestoreWake : NSObject {
    uint64_t checks;
}
@property(nonatomic) uint64_t host;
@property(nonatomic) CFRunLoopObserverRef observer;
@end

@implementation VeinRestoreWake
- (void)dealloc {
    if (_observer) {
        CFRunLoopObserverInvalidate(_observer);
        CFRelease(_observer);
    }
}

- (void)stop:(NSWindow *)window posted:(BOOL)posted {
    CFRunLoopObserverInvalidate(_observer);
    [NSNotificationCenter.defaultCenter removeObserver:self];
    if (getenv("VEIN_TRACE_RESTORE")) {
        fprintf(stderr, "VEIN_RESTORE host=%llu checks=%llu posted=%d valid=%d\n",
            _host, checks, posted, CFRunLoopObserverIsValid(_observer));
    }
    objc_setAssociatedObject(window, &restoreKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (void)closing:(NSNotification *)note {
    [self stop:note.object posted:NO];
}

- (void)beforeWaiting {
    @autoreleasepool {
        checks++;
        NSWindow *w = (__bridge NSWindow *)blood_mac_nswindow(_host);
        if (!w || objc_getAssociatedObject(w, &restoreKey) != self || !shown(w)) return;
        // Use a non-input kind. A full inbox already has work for Runner.
        // Leave the observer in place on refusal, without scheduling a retry.
        if (blood_ui_post_event(_host, 0x56525354u, 0, 0, 0)) [self stop:w posted:YES];
    }
}
@end

uint8_t vein_mac_arm_restore(uint64_t host) {
    if (!host || !NSThread.isMainThread || !NSApp) return 0;
    @autoreleasepool {
        NSWindow *w = (__bridge NSWindow *)blood_mac_nswindow(host);
        if (!w || [w isKindOfClass:NSPanel.class]) return 0;
        VeinRestoreWake *wake = objc_getAssociatedObject(w, &restoreKey);
        if (wake && wake.host != host) return 0;
        if (shown(w)) {
            // An ordinary event can return first, especially on deminiaturize.
            [wake stop:w posted:NO];
            return 0;
        }
        if (wake) return CFRunLoopObserverIsValid(wake.observer);
        wake = [VeinRestoreWake new];
        if (!wake) return 0;
        wake.host = host;
        __weak VeinRestoreWake *target = wake;
        wake.observer = CFRunLoopObserverCreateWithHandler(NULL, kCFRunLoopBeforeWaiting, true, 0,
            ^(__unused CFRunLoopObserverRef observer, __unused CFRunLoopActivity activity) {
                [target beforeWaiting];
            });
        if (!wake.observer) return 0;
        objc_setAssociatedObject(w, &restoreKey, wake, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [NSNotificationCenter.defaultCenter addObserver:wake selector:@selector(closing:)
            name:NSWindowWillCloseNotification object:w];
        CFRunLoopAddObserver(CFRunLoopGetMain(), wake.observer, kCFRunLoopDefaultMode);
        if (!CFRunLoopContainsObserver(CFRunLoopGetMain(), wake.observer, kCFRunLoopDefaultMode)) {
            [wake stop:w posted:NO];
            return 0;
        }
        return 1;
    }
}
