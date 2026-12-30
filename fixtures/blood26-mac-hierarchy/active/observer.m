#import <AppKit/AppKit.h>
#import <QuartzCore/CAMetalLayer.h>
#include <stdio.h>
#include <stdint.h>

extern void *blood_mac_nswindow(uint64_t host);
uint64_t vein_hierarchy_ax(uint64_t host, uint64_t step);

static NSView *metal_view(NSView *view) {
    if ([view.layer isKindOfClass:CAMetalLayer.class]) return view;
    for (NSView *child in view.subviews) {
        NSView *found = metal_view(child);
        if (found) return found;
    }
    return nil;
}

#define CHECK(test) do { if (!(test)) { fprintf(stderr, "AX step=%llu failed %s\n", step, #test); return 9; } } while (0)

static void down(NSWindow *window) {
    unichar code = NSDownArrowFunctionKey;
    NSString *text = [NSString stringWithCharacters:&code length:1];
    for (NSEventType type = NSEventTypeKeyDown; type <= NSEventTypeKeyUp; ++type) {
        [NSApp postEvent:[NSEvent keyEventWithType:type location:NSZeroPoint modifierFlags:0
            timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:window.windowNumber
            context:nil characters:text charactersIgnoringModifiers:text isARepeat:NO keyCode:125] atStart:NO];
    }
}

uint64_t vein_hierarchy_ax(uint64_t host, uint64_t step) {
    static id<NSAccessibility> peer, original, replacement, revealed;
    @autoreleasepool {
        NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
        if (!window || !window.isVisible || !window.isKeyWindow) return 0;
        CHECK([window.title isEqualToString:@"Vein active row"]);
        NSView *view = metal_view(window.contentView);
        CHECK(view && ((CAMetalLayer *)view.layer).device);
        id<NSAccessibility> group = view.accessibilityChildren.firstObject;
        if (!group) return 0;
        if (!step) {
            fprintf(stderr, "AX VoiceOver=%d scale=%.2f\n", NSWorkspace.sharedWorkspace.isVoiceOverEnabled,
                    window.backingScaleFactor);
            return 1;
        }
        NSArray *children = group.accessibilityChildren;
        CHECK(children.count == 2);
        id<NSAccessibility> header = children.firstObject, list = children.lastObject;
        NSArray *rows = list.accessibilityChildren;
        BOOL collapsed = step >= 11 && step <= 14;
        NSUInteger count = collapsed ? 1 : step == 7 ? 2 : step == 15 ? 4 : 3;
        if (rows.count != count) return 0;
        id<NSAccessibility> focus = [view accessibilityFocusedUIElement];
        id<NSAccessibility> parent = step == 10 ? nil : rows[0];
        id<NSAccessibility> selected = collapsed || step == 10 ? rows[0]
            : step >= 3 && step <= 6 ? rows[2] : rows[1];
        BOOL baseline = (step == 2 && focus == list) || (step == 3 && focus == group);
        id<NSAccessibility> expected = group;
        switch (step) {
            case 1: case 3: case 4: case 6: expected = rows[1]; break;
            case 2: case 5: case 8: case 10: expected = rows[2]; break;
            case 12: expected = parent; break;
            case 13: expected = header; break;
        }
        if (step == 15) {
            CHECK(!NSIntersectsRect([rows[3] accessibilityFrame], list.accessibilityFrame));
            CHECK(focus == group);
        }
        if (!baseline && focus != expected) return 0;
        if (step == 4 && header.accessibilitySortDirection != NSAccessibilitySortDirectionDescending) return 0;
        if (step == 6 && rows[1] != original) return 0;
        if (step == 10 && [rows[0] accessibilityIndex] != 41) return 0;
        CHECK(list.accessibilityRowCount == (collapsed ? 99997 : step == 7 ? 99999 : 100000));
        CHECK(!parent || parent.isAccessibilityExpanded == !collapsed);
        CHECK([group.accessibilityRole isEqual:NSAccessibilityGroupRole] && [group.accessibilityLabel isEqual:@"Items"]);
        CHECK([header.accessibilityRole isEqual:NSAccessibilityButtonRole]);
        BOOL outline = [list.accessibilityRole isEqual:NSAccessibilityOutlineRole];
        CHECK(outline || [list.accessibilityRole isEqual:NSAccessibilityListRole]);
        if (outline) {
            CHECK([list.accessibilitySelectedRows isEqual:@[selected]]);
            CHECK([list.accessibilityRows isEqual:rows] && (!parent || parent.isAccessibilityDisclosed == !collapsed));
            CHECK(header.accessibilitySortDirection == (step < 4 || step >= 6 ? NSAccessibilitySortDirectionAscending
                                                                : NSAccessibilitySortDirectionDescending));
        } else {
            CHECK(step <= 3 && !parent.isAccessibilityDisclosed && !list.accessibilitySelectedRows.count);
        }
        for (NSUInteger i = 0; i < rows.count; i++) {
            id<NSAccessibility> row = rows[i];
            CHECK(row.accessibilityParent == list && [row.accessibilityRole isEqual:NSAccessibilityRowRole]);
            CHECK(row.accessibilityIndex == (step == 10 ? 41 : 40) + (NSInteger)i);
            CHECK([row.accessibilityLabel isEqual:row == parent ? @"Parent" : @"Same"]);
            CHECK(row.accessibilityDisclosureLevel == (outline && row != parent));
            CHECK(row.isAccessibilitySelected == (row == selected));
            CHECK(row.isAccessibilityFocused == (row == focus));
            if (row == focus) CHECK(NSIntersectsRect(row.accessibilityFrame, list.accessibilityFrame));
        }
        CHECK(group.isAccessibilityFocused == (group == focus) && list.isAccessibilityFocused == (list == focus));
        CHECK(header.isAccessibilityFocused == (header == focus));
        fprintf(stderr, "AX step=%llu list=%s count=%ld realized=%lu focus=%s/%ld selected=%ld disclosed=%d sort=%ld\n",
                step, list.accessibilityRole.UTF8String, list.accessibilityRowCount, rows.count, focus.accessibilityRole.UTF8String,
                focus.accessibilityIndex, selected.accessibilityIndex, parent.isAccessibilityDisclosed, header.accessibilitySortDirection);
        if (baseline) return 5;
        switch (step) {
            case 1: peer = rows[1]; original = rows[2]; break;
            case 2: CHECK(focus == original); break;
            case 3: CHECK(focus == peer); break;
            case 4: CHECK(focus == peer); down(window); break;
            case 5: // Queue a press just before replacing the displayed route.
                CHECK(focus == original && [original accessibilityPerformPress]);
                break;
            case 6:
                CHECK(focus == original && selected == peer && [original accessibilityPerformPress]);
                break;
            case 7:
                CHECK(!original.isAccessibilityEnabled && ![original accessibilityPerformPress]);
                break;
            case 8:
                replacement = rows[2];
                CHECK(replacement != original && ![original accessibilityPerformPress]);
                break;
            case 9: CHECK(rows[2] == replacement); break;
            case 10:
                revealed = rows[2];
                CHECK(rows[0] == peer && rows[1] == replacement && revealed != replacement);
                break;
            case 11:
                CHECK(![revealed accessibilityPerformPress] && ![replacement accessibilityPerformPress]);
                break;
            case 14: CHECK(!parent.isAccessibilityEnabled); break;
            case 15: peer = original = replacement = revealed = nil; break;
        }
        return 1;
    }
}
