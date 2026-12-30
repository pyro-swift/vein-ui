#import "keyboard.h"
#ifdef NDEBUG
#error "The AppKit observer requires assertions"
#endif

uint64_t vein_hierarchy_ax(uint64_t host, uint64_t step);
void vein_before_post(id target, NSAccessibilityNotificationName name, NSDictionary *info);

static __weak NSView *owned;
static NSMutableArray *seen;
static uint64_t phase;

// Retain each incarnation for this bounded replay. Identically labelled rows
// keep their letter on reorder but must get a new letter after retirement.
static NSString *tag(id object) {
    NSUInteger index = [seen indexOfObjectIdenticalTo:object];
    if (index == NSNotFound) {
        assert(object && seen.count < 16);
        index = seen.count;
        [seen addObject:object];
    }
    return [NSString stringWithFormat:@"%c", (int)('A' + index)];
}

static NSString *identify(id object, NSArray *rows, id group, id header, id list) {
    if (object == owned) return @"view";
    if (object == group) return @"group";
    if (object == header) return @"header";
    if (object == list) return @"list";
    if (!object) return @"none";
    assert([rows indexOfObjectIdenticalTo:object] != NSNotFound);
    assert(NSIntersectsRect([object accessibilityFrame], [list accessibilityFrame]));
    return tag(object);
}

static void snapshot(id<NSAccessibility> target, NSAccessibilityNotificationName name, NSDictionary *info) {
    id<NSAccessibility> group = owned.accessibilityChildren.firstObject;
    NSArray *children = group.accessibilityChildren;
    assert(children.count == 2);
    id<NSAccessibility> header = children.firstObject, list = children.lastObject;
    NSArray *rows = list.accessibilityChildren;
    assert(rows.count && rows.count <= 4);
    NSMutableString *order = [NSMutableString string], *flags = [NSMutableString string];
    NSMutableString *selected = [NSMutableString string], *expanded = [NSMutableString string];
    id focus = owned.accessibilityFocusedUIElement;
    for (NSUInteger i = 0; i < rows.count; i++) {
        id<NSAccessibility> row = rows[i];
        assert(row.accessibilityParent == list && [row.accessibilityRole isEqual:NSAccessibilityRowRole]);
        // The stock and active controls retain E at its old bounds and index.
        BOOL shifted = phase >= 19;
        BOOL retained = shifted && row == seen[4];
        assert([row.accessibilityLabel isEqual:(shifted || i) ? @"Same" : @"Parent"]);
        assert(row.accessibilityIndex == (retained ? 41 : (NSInteger)((shifted ? 50 : 40) + i)));
        assert(row.isAccessibilityFocused == (focus == row));
        assert(NSIntersectsRect(row.accessibilityFrame, list.accessibilityFrame) == (i < 3 || retained));
        NSString *letter = tag(row);
        [order appendString:letter];
        if (row.isAccessibilitySelected) [flags appendString:letter];
        if (row.isAccessibilityDisclosed) [expanded appendString:letter];
    }
    if (!name && phase >= 19 && [rows indexOfObjectIdenticalTo:seen[4]] == NSNotFound) {
        assert(![seen[4] isAccessibilityEnabled] && ![seen[4] accessibilityPerformPress]);
        fprintf(stderr, "Retired step=%llu id=E enabled=0 press=0\n", phase);
    }
    NSMutableString *visible = [NSMutableString string];
    if ([list.accessibilityRole isEqual:NSAccessibilityOutlineRole]) {
        assert([list.accessibilityRows isEqualToArray:rows]);
        for (id row in list.accessibilityVisibleRows) [visible appendString:tag(row)];
    }
    for (id row in list.accessibilitySelectedRows) {
        assert([rows indexOfObjectIdenticalTo:row] != NSNotFound);
        [selected appendString:tag(row)];
    }
    if (name) {
        NSString *to = identify(target, rows, group, header, list);
        NSMutableString *hints = [NSMutableString string];
        for (id changed in info[NSAccessibilityUIElementsKey])
            [hints appendString:identify(changed, rows, group, header, list)];
        fprintf(stderr, "Post step=%llu name=%s to=%s role=%s hints=%s ", phase, name.UTF8String,
                to.UTF8String, target.accessibilityRole.UTF8String, hints.UTF8String);
    } else {
        fprintf(stderr, "Read step=%llu ", phase);
    }
    fprintf(stderr, "list=%s count=%ld rows=%s visible=%s focus=%s flags=%s selected=%s disclosed=%s sort=%ld\n",
            list.accessibilityRole.UTF8String, list.accessibilityRowCount, order.UTF8String, visible.UTF8String,
            phase ? identify(focus, rows, group, header, list).UTF8String : "warmup", flags.UTF8String,
            selected.UTF8String, expanded.UTF8String, header.accessibilitySortDirection);
}

void vein_before_post(id target, NSAccessibilityNotificationName name, NSDictionary *info) {
    if (owned) snapshot(target, name, info);
}

uint64_t vein_hierarchy_ax(uint64_t host, uint64_t step) {
    @autoreleasepool {
        NSWindow *window = (__bridge NSWindow *)blood_mac_nswindow(host);
        if (!window.isKeyWindow || !window.isVisible) return 0;
        assert([window.title isEqual:@"Vein outline posts"]);
        NSView *view = metal_view(window.contentView);
        assert(view && ((CAMetalLayer *)view.layer).device);
        if (!step) {
            owned = view;
            seen = [NSMutableArray array];
            fprintf(stderr, "Window VoiceOver=%d scale=%.2f\n", NSWorkspace.sharedWorkspace.isVoiceOverEnabled,
                    window.backingScaleFactor);
        }
        assert(phase == step && view == owned);
        snapshot(nil, nil, nil);
        phase++;
        if (step == 2) post_down(window);
        if (step == 5) assert([seen[2] accessibilityPerformPress]);
        if (step == 7 || step == 8) {
            assert(![seen[2] isAccessibilityEnabled] && ![seen[2] accessibilityPerformPress]);
            fprintf(stderr, "Retired step=%llu id=C enabled=0 press=0\n", step);
        }
        return 1;
    }
}
