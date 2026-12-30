#import "keyboard.h"

uint64_t vein_navigation_post(uint64_t host, uint64_t count);

uint64_t vein_navigation_post(uint64_t host, uint64_t count) {
    @autoreleasepool {
        NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
        if (!window.isKeyWindow || !window.isVisible || ![window.title isEqual:@"Vein navigation"]) return 0;
        NSView *view = metal_view(window.contentView);
        if (!view) return 0;
        if (!count) return 1;
        for (uint64_t i = 0; i < count; i++) post_down(window);
        return count;
    }
}
