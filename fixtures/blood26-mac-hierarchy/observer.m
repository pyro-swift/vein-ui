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

// Poll AppKit only. No Scene, cache fields, wire buffers or application state.
// Zero means the previous frame is still visible. Five identifies the exact flat control.
uint64_t vein_hierarchy_ax(uint64_t host, uint64_t step) {
    static id<NSAccessibility> original, peer, replacement;
    @autoreleasepool {
        NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
        if (!window || !window.isVisible || !window.isKeyWindow) return 0;
        CHECK([window.title isEqualToString:@"Vein owned hierarchy"]);
        NSView *view = metal_view(window.contentView);
        CHECK(view && ((CAMetalLayer *)view.layer).device);
        id<NSAccessibility> group = view.accessibilityChildren.firstObject;
        if (!group) return 0;
        NSArray *children = group.accessibilityChildren;
        CHECK(children.count == 2);
        id<NSAccessibility> header = children.firstObject, list = children.lastObject;
        NSArray *rows = list.accessibilityChildren;
        if (!step) {
            fprintf(stderr, "AX VoiceOver=%d\n", NSWorkspace.sharedWorkspace.isVoiceOverEnabled);
            return 1;
        }
        NSUInteger visible = step >= 6 ? 1 : step == 3 ? 2 : 3;
        if (rows.count != visible || (step == 2 && rows[1] != original)) return 0;
        id<NSAccessibility> parent = rows[0], current = step == 2 ? rows[1] : rows.lastObject;
        if ([view accessibilityFocusedUIElement] != current) return 0;
        if (step == 5 && header.accessibilitySortDirection != NSAccessibilitySortDirectionAscending) return 0;
        if (step == 7 && ![list.accessibilityRole isEqual:NSAccessibilityListRole]) return 0;
        CHECK(list.accessibilityRowCount == 99997 + (NSInteger)visible);
        CHECK(parent.isAccessibilityExpanded == (step < 6));
        CHECK([header.accessibilityRole isEqual:NSAccessibilityButtonRole]);
        for (NSUInteger i = 0; i < rows.count; i++) {
            id<NSAccessibility> row = rows[i];
            CHECK(row.accessibilityParent == list && row.accessibilityIndex == 40 + (NSInteger)i);
            CHECK([row.accessibilityRole isEqual:NSAccessibilityRowRole]);
            CHECK([row.accessibilityLabel isEqual:i == 0 ? @"Parent" : @"Same"]);
            CHECK(row.isAccessibilitySelected == (row == rows.lastObject));
            CHECK(row.isAccessibilityFocused == (row == current));
        }
        fprintf(stderr, "AX step=%llu scale=%.2f role=%s row=%s subrole=%s count=%ld visible=%lu focus=%ld selected=%ld expanded=%d disclosed=%d level=%ld sort=%ld selectedRows=%lu\n",
            step, window.backingScaleFactor, list.accessibilityRole.UTF8String, current.accessibilityRole.UTF8String,
            current.accessibilitySubrole.UTF8String, (long)list.accessibilityRowCount, (unsigned long)rows.count,
            (long)current.accessibilityIndex, (long)[rows.lastObject accessibilityIndex], parent.isAccessibilityExpanded,
            parent.isAccessibilityDisclosed, (long)current.accessibilityDisclosureLevel, (long)header.accessibilitySortDirection,
            (unsigned long)list.accessibilitySelectedRows.count);
        if ((step == 1 || step == 7) && [list.accessibilityRole isEqual:NSAccessibilityListRole]) {
            CHECK([current.accessibilitySubrole isEqual:NSAccessibilityTableRowSubrole]);
            CHECK(current.accessibilityDisclosureLevel == 0 && !parent.isAccessibilityDisclosed);
            CHECK(header.accessibilitySortDirection == NSAccessibilitySortDirectionUnknown);
            CHECK(list.accessibilitySelectedRows.count == 0);
            if (step == 1) return 5;
            CHECK(!header.accessibilitySubrole && [header accessibilityPerformPress]);
            return 1;
        }
        CHECK([list.accessibilityRole isEqual:NSAccessibilityOutlineRole]);
        CHECK([header.accessibilitySubrole isEqual:NSAccessibilitySortButtonSubrole]);
        CHECK(header.accessibilitySortDirection == ((step == 1 || step == 5)
            ? NSAccessibilitySortDirectionAscending : NSAccessibilitySortDirectionDescending));
        CHECK([current.accessibilitySubrole isEqual:NSAccessibilityOutlineRowSubrole]);
        CHECK(current.accessibilityDisclosureLevel == (current == parent ? 0 : 1));
        CHECK(parent.isAccessibilityDisclosed == (step < 6));
        CHECK([list.accessibilityRows isEqual:rows] && [list.accessibilityVisibleRows isEqual:rows]);
        CHECK([list.accessibilitySelectedRows isEqual:@[rows.lastObject]]);
        switch (step) {
            case 1:
                original = current;
                peer = rows[1];
                // Already queued before the next projection supersedes this frame.
                CHECK([original accessibilityPerformPress]);
                break;
            case 2:
                CHECK(current == original && rows[2] == peer);
                CHECK([current accessibilityPerformPress]);
                break;
            case 3:
                CHECK(current == peer && !original.isAccessibilityEnabled);
                CHECK(![original accessibilityPerformPress]);
                break;
            case 4:
                replacement = rows[2];
                CHECK(replacement != original && current == replacement && rows[1] == peer);
                CHECK(![original accessibilityPerformPress]);
                break;
            case 5:
                // Insertion can schedule focus paint. Wait for a subsequent sort-only
                // projection before trying the fresh action against the settled row.
                CHECK(current == replacement && ![original accessibilityPerformPress]);
                CHECK([replacement accessibilityPerformPress]);
                break;
            case 6:
                CHECK(![replacement accessibilityPerformPress] && ![peer accessibilityPerformPress]);
                original = peer = replacement = nil;
                break;
        }
        return 1;
    }
}
