#import <AppKit/AppKit.h>
#include <stdint.h>

// Blood pkg/ui/mac/ui_abi.h. The lookup validates the generation and returns
// an autoreleased reference. Never retain a window across turns.
extern void *blood_mac_nswindow(uint64_t host);
uint8_t vein_mac_window_visibility(uint64_t host);

uint8_t vein_mac_window_visibility(uint64_t host) {
    if (!host || ![NSThread isMainThread] || !NSApp) return 2;
    @autoreleasepool {
        NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
        if (!window) return 2;
        return window.isVisible && !window.isMiniaturized && !(NSApp.isHidden && window.canHide);
    }
}
