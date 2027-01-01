// Only the single trial window in this process can receive events.
#import <Cocoa/Cocoa.h>

static NSWindow *owned;
static double now(void) { return NSProcessInfo.processInfo.systemUptime; }
static void check(void) {
    if (!NSApp.active || NSApp.keyWindow != owned || !owned.visible) exit(42);
}

static void observe(void) {
    id item = [NSApp accessibilityFocusedUIElement];
    NSString *role = [item respondsToSelector:@selector(accessibilityRole)] ? [item accessibilityRole] : nil;
    NSString *label = [item respondsToSelector:@selector(accessibilityLabel)] ? [item accessibilityLabel] : nil;
    fprintf(stderr, "AX %.9f %s %s\n", now(), role.UTF8String ?: "-", label.UTF8String ?: "-");
}

static void post(void) {
    check();
    observe();
    char key = *getenv("KEY323");
    BOOL shift = key == 's';
    NSString *text = key == 'x' ? @"x" : key == 'e' ? @"\r" :
                     key == 't' ? @"\t" : shift ? @"\031" : @" ";
    unsigned short code = key == 'x' ? 7 : key == 'e' ? 36 :
                          key == 't' || shift ? 48 : 49;
    for (int i=0; i<2; i++) {
        NSEvent *ev = [NSEvent keyEventWithType:i ? NSEventTypeKeyUp : NSEventTypeKeyDown
                     location:NSZeroPoint modifierFlags:shift ? NSEventModifierFlagShift : 0
                     timestamp:now() windowNumber:owned.windowNumber context:nil
                     characters:text charactersIgnoringModifiers:shift ? @"\t" : text
                     isARepeat:NO keyCode:code];
        [NSApp postEvent:ev atStart:NO];
        fprintf(stderr, "POST %.9f %d %d\n", now(), code, i);
    }
}

uint64_t step323(void) {
    static double start;
    static int tick;
    static BOOL sent;
    if (!owned) {
        if (!getenv("KEY323") || !getenv("PHASE323") || !getenv("CHANGE323")) exit(2);
        if (!NSApp.active || !NSApp.keyWindow.visible) return 0;
        owned = NSApp.keyWindow;
        start = now();
        [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown | NSEventMaskKeyUp
            handler:^NSEvent *(NSEvent *e) {
                if (e.window == owned)
                    fprintf(stderr, "EVENT %.9f %d %d\n", now(), e.keyCode, e.type == NSEventTypeKeyUp);
                return e;
            }];
        char key = *getenv("KEY323");
        fprintf(stderr, "START %.9f\n", start);
        return key == 'b' || key == 'e' ? 2 : 1;
    }
    check();
    double age = now() - start;
    char phase = *getenv("PHASE323");
    if (!sent && phase != 'd' && age >= (phase == 'b' ? .75 : 1.25)) {
        post();
        sent = YES;
    }
    if (!tick && age >= 1) {
        tick++;
        fprintf(stderr, "BEGIN %.9f\n", now());
        if (phase == 'd') post();
        return 10 + atoi(getenv("CHANGE323"));
    }
    if (tick == 1 && age >= 2) {
        tick++;
        fprintf(stderr, "SECOND %.9f\n", now());
        return 20;
    }
    if (age > 2.15) {
        observe();
        return 30;
    }
    return 0;
}

uint64_t mark323(uint64_t kind) {
    fprintf(stderr, "MARK %.9f %llu\n", now(), (unsigned long long)kind);
    return 0;
}
