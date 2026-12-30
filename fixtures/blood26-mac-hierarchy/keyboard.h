#import <AppKit/AppKit.h>
#import <QuartzCore/CAMetalLayer.h>
#include <stdio.h>
#include <stdint.h>

extern void *blood_mac_nswindow(uint64_t host);

static NSView *metal_view(NSView *view) {
    if ([view.layer isKindOfClass:CAMetalLayer.class]) return view;
    for (NSView *child in view.subviews) {
        NSView *found = metal_view(child);
        if (found) return found;
    }
    return nil;
}

static void post_down(NSWindow *window) {
    unichar code = NSDownArrowFunctionKey;
    NSString *text = [NSString stringWithCharacters:&code length:1];
    for (NSEventType type = NSEventTypeKeyDown; type <= NSEventTypeKeyUp; ++type) {
        [NSApp postEvent:[NSEvent keyEventWithType:type location:NSZeroPoint modifierFlags:0
            timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:window.windowNumber
            context:nil characters:text charactersIgnoringModifiers:text isARepeat:NO keyCode:125] atStart:NO];
    }
}
