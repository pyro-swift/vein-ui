#import "keyboard.h"

enum { StepWarmup = 0, StepList, StepWrapper, StepSorted, StepAway };

uint64_t vein_hierarchy_ax(uint64_t host, uint64_t step, uint64_t post);

uint64_t vein_hierarchy_ax(uint64_t host, uint64_t step, uint64_t post) {
    @autoreleasepool {
        NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
        if (!window.isKeyWindow || !window.isVisible || ![window.title isEqual:@"Vein focus repaint"]) return 0;
        NSView *view = metal_view(window.contentView);
        id<NSAccessibility> group = view.accessibilityChildren.firstObject;
        id<NSAccessibility> list = group.accessibilityChildren.lastObject;
        NSArray *rows = list.accessibilityChildren;
        if (rows.count != 3) return 0;
        if (step == StepWarmup) return 1;
        id<NSAccessibility> focus = [view accessibilityFocusedUIElement];
        BOOL outline = [list.accessibilityRole isEqual:NSAccessibilityOutlineRole];
        id<NSAccessibility> expected = step == StepList ? list : group;
        if (outline) {
            id<NSAccessibility> header = group.accessibilityChildren.firstObject;
            if (header.accessibilitySortDirection != (step < StepSorted ? NSAccessibilitySortDirectionAscending
                                                                : NSAccessibilitySortDirectionDescending)) return 0;
            expected = rows[step == StepList ? 2 : 1];
        }
        if (step == StepAway) {
            expected = group.accessibilityChildren.firstObject;
            if (![expected.accessibilityRole isEqual:NSAccessibilityButtonRole]) return 0;
        }
        if (focus != expected || !focus.isAccessibilityFocused) return 0;
        fprintf(stderr, "AX focus=%s/%ld scale=%.2f post=%llu\n", focus.accessibilityRole.UTF8String,
                focus.accessibilityIndex, window.backingScaleFactor, post);
        if (post) post_down(window);
        return 1;
    }
}
