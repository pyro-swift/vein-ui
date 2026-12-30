#import <AppKit/AppKit.h>
#import <QuartzCore/CAMetalLayer.h>
#include <stdint.h>
#include <stdio.h>

extern void *blood_mac_nswindow(uint64_t host);
uint64_t vein_hierarchy_ax(uint64_t host, uint64_t step, uint64_t post);

static NSView *metal_view(NSView *view) {
    if ([view.layer isKindOfClass:CAMetalLayer.class]) return view;
    for (NSView *child in view.subviews) {
        NSView *found = metal_view(child);
        if (found) return found;
    }
    return nil;
}

uint64_t vein_hierarchy_ax(uint64_t host, uint64_t step, uint64_t post) {
    @autoreleasepool {
        NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
        if (!window.isKeyWindow || !window.isVisible || ![window.title isEqual:@"Vein focus repaint"]) return 0;
        NSView *view = metal_view(window.contentView);
        id<NSAccessibility> group = view.accessibilityChildren.firstObject;
        id<NSAccessibility> list = group.accessibilityChildren.lastObject;
        NSArray *rows = list.accessibilityChildren;
        if (rows.count != 3) return 0;
        if (step == 0) return 1;
        id<NSAccessibility> focus = [view accessibilityFocusedUIElement];
        BOOL outline = [list.accessibilityRole isEqual:NSAccessibilityOutlineRole];
        id<NSAccessibility> expected = step == 1 ? list : group;
        if (outline) {
            id<NSAccessibility> header = group.accessibilityChildren.firstObject;
            if (header.accessibilitySortDirection != (step < 3 ? NSAccessibilitySortDirectionAscending
                                                                : NSAccessibilitySortDirectionDescending)) return 0;
            expected = rows[step == 1 ? 2 : 1];
        }
        if (step == 4) expected = group.accessibilityChildren.firstObject;
        if (focus != expected || !focus.isAccessibilityFocused) return 0;
        fprintf(stderr, "AX focus=%s/%ld scale=%.2f post=%llu\n", focus.accessibilityRole.UTF8String,
                focus.accessibilityIndex, window.backingScaleFactor, post);
        if (post) {
            unichar code = NSDownArrowFunctionKey;
            NSString *text = [NSString stringWithCharacters:&code length:1];
            for (NSEventType type = NSEventTypeKeyDown; type <= NSEventTypeKeyUp; ++type) {
                [NSApp postEvent:[NSEvent keyEventWithType:type location:NSZeroPoint modifierFlags:0
                    timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:window.windowNumber
                    context:nil characters:text charactersIgnoringModifiers:text isARepeat:NO keyCode:125] atStart:NO];
            }
        }
        return 1;
    }
}
