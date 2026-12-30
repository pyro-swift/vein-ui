// Windowless NSTextInputClient input and public Mac host output, independent of Scene delivery.
// See docs/mac-field-route27.md for Apple's unmark contract and Rune's cancellation and resumption cases.
#import <Cocoa/Cocoa.h>
#include "ui_abi.h"

@interface NSView (ShellHandle)
@property (nonatomic, assign) uint64_t shellHandle;
@end

typedef NSView<NSTextInputClient> TextView;

#define CHECK(test) do { if (!(test)) { \
    fprintf(stderr, "%s:%d failed %s\n", __func__, __LINE__, #test); return false; \
} } while (0)

static bool accept_once(uint64_t host, TextView *view) {
    HostEvent events[4] = {0};
    NSRange current = NSMakeRange(NSNotFound, 0);
    [view setMarkedText:@"👩‍💻e\u0301字" selectedRange:NSMakeRange(5, 2) replacementRange:current];
    CHECK([view hasMarkedText]);
    CHECK(blood_ui_poll(host, 0, events, 4) == 1);
    CHECK(events[0].kind == UI_EV_PREEDIT && events[0].mods == 17);
    [view unmarkText];
    [view unmarkText];
    CHECK(![view hasMarkedText]);
    uint64_t count = blood_ui_poll(host, 0, events, 4);
    CHECK(events[0].kind == UI_EV_PREEDIT && events[0].mods == 0);
    if (count == 1 && blood_ui_ime_commit(host, NULL, 0) == 0) {
        fprintf(stderr, "Active unmark cleared the candidate without a commit\n");
        return false;
    }
    CHECK(count == 2);
    CHECK(events[1].kind == UI_EV_COMMIT && events[1].mods == UI_COMMIT_COMPOSED);
    CHECK(events[1].a == 17 && events[1].b == 0x1F469);
    CHECK(events[0].t_ns == events[1].t_ns);
    uint8_t bytes[17] = {0};
    CHECK(blood_ui_ime_commit(host, NULL, 0) == 17);
    CHECK(blood_ui_ime_commit(host, bytes, 16) == 17 && bytes[0] == 0);
    CHECK(blood_ui_ime_commit(host, bytes, sizeof bytes) == 17);
    CHECK(memcmp(bytes, "👩‍💻e\u0301字", sizeof bytes) == 0);
    CHECK(blood_ui_ime_commit(host, NULL, 0) == 0);
    CHECK(blood_ui_poll(host, 0, events, 4) == 0);
    return true;
}

static bool fresh_commit(uint64_t host, TextView *view) {
    HostEvent events[4];
    uint8_t bytes[8];
    [view insertText:@"!" replacementRange:NSMakeRange(NSNotFound, 0)];
    CHECK(blood_ui_poll(host, 0, events, 4) == 1);
    CHECK(events[0].kind == UI_EV_COMMIT && events[0].mods == 0 && events[0].a == 1);
    CHECK(blood_ui_ime_commit(host, bytes, sizeof bytes) == 1 && bytes[0] == '!');
    CHECK(blood_ui_ime_commit(host, NULL, 0) == 0);
    return true;
}

#ifdef TEST_BOUND_IME
uint64_t blood_mac_receipt_hold_edits(uint64_t, uint64_t, uint64_t, uint64_t);

// Change the binding before Scene has seen the queued mark. No inactive cursor
// or empty setMarkedText can mask a stale native snapshot in this control.
static bool rebind(uint64_t host, TextView *view, uint64_t before, uint64_t after) {
    HostEvent events[4];
    blood_mac_receipt_hold_edits(host, 0, 0, before);
    [view setMarkedText:@"old" selectedRange:NSMakeRange(3, 0)
        replacementRange:NSMakeRange(NSNotFound, 0)];
    CHECK([view hasMarkedText]);
    blood_mac_receipt_hold_edits(host, 0, 0, after);
    CHECK(![view hasMarkedText]);
    [view unmarkText];
    [view unmarkText];
    CHECK(blood_ui_poll(host, 0, events, 4) == 0);
    CHECK(blood_ui_ime_commit(host, NULL, 0) == 0);
    return fresh_commit(host, view);
}
#endif

static bool resume_then_cancel(uint64_t host, TextView *view) {
    HostEvent events[4];
    NSRange current = NSMakeRange(NSNotFound, 0);
    uint8_t bytes[8];
    [view setMarkedText:@"old" selectedRange:NSMakeRange(3, 0) replacementRange:current];
    [view setMarkedText:@"字" selectedRange:NSMakeRange(1, 0) replacementRange:current];
    [view unmarkText];
    [view setMarkedText:@"next" selectedRange:NSMakeRange(1, 2) replacementRange:current];
    CHECK(blood_ui_poll(host, 0, events, 4) == 3);
    CHECK(events[0].kind == UI_EV_PREEDIT && events[0].mods == 0);
    CHECK(events[1].kind == UI_EV_COMMIT && events[1].mods == UI_COMMIT_COMPOSED);
    CHECK(blood_ui_ime_commit(host, bytes, sizeof bytes) == 3 && memcmp(bytes, "字", 3) == 0);
    CHECK(events[2].kind == UI_EV_PREEDIT && events[2].mods == 4);
    CHECK(events[2].a == 1 && events[2].b == 3);
    CHECK(blood_ui_ime_preedit(host, bytes, sizeof bytes) == 4 && memcmp(bytes, "next", 4) == 0);
    [view setMarkedText:@"" selectedRange:NSMakeRange(0, 0) replacementRange:current];
    [view unmarkText];
    CHECK(![view hasMarkedText] && blood_ui_ime_commit(host, NULL, 0) == 0);
    CHECK(blood_ui_poll(host, 0, events, 4) == 1);
    CHECK(events[0].kind == UI_EV_PREEDIT && events[0].mods == 0);
    return fresh_commit(host, view);
}

static bool full_inbox(uint64_t host, TextView *view) {
    HostEvent events[256];
    NSRange current = NSMakeRange(NSNotFound, 0);
    uint8_t bytes[8];
    for (int i = 0; i < 255; ++i) [view insertText:@"q" replacementRange:current];
    [view setMarkedText:@"keep" selectedRange:NSMakeRange(1, 2) replacementRange:current];
    [view unmarkText];
    CHECK([view hasMarkedText]);
    CHECK(blood_ui_ime_preedit(host, bytes, sizeof bytes) == 4 && memcmp(bytes, "keep", 4) == 0);
    CHECK(blood_ui_poll(host, 0, events, 1) == 1 && events[0].kind == UI_EV_COMMIT);
    CHECK(blood_ui_ime_commit(host, bytes, sizeof bytes) == 1 && bytes[0] == 'q');
    // One free slot. A single composed commit also clears the mark.
    [view unmarkText];
    CHECK(![view hasMarkedText]);
    CHECK(blood_ui_poll(host, 0, events, 256) == 255);
    for (int i = 0; i < 254; ++i) {
        CHECK(events[i].kind == UI_EV_COMMIT && events[i].mods == 0);
        CHECK(blood_ui_ime_commit(host, bytes, sizeof bytes) == 1 && bytes[0] == 'q');
    }
    CHECK(events[254].kind == UI_EV_COMMIT && events[254].mods == UI_COMMIT_COMPOSED);
    CHECK(blood_ui_ime_commit(host, bytes, sizeof bytes) == 4 && memcmp(bytes, "keep", 4) == 0);
    CHECK(blood_ui_ime_commit(host, NULL, 0) == 0);
    return fresh_commit(host, view);
}

// Simulate a synchronous input-context callback on host discard. Observe the public
// FIFO before adoption can erase any accidentally accepted candidate.
void ui_shell_test_set_theme_views(uint64_t, void *, void *, void *, void *, bool);

@interface DiscardContext : NSTextInputContext
@property BOOL discarded;
@property uint64_t pendingBytes;
@end

@implementation DiscardContext
- (void)discardMarkedText {
    TextView *view = (TextView *)self.client;
    [view unmarkText];
    self.pendingBytes = blood_ui_ime_commit(view.shellHandle, NULL, 0);
    self.discarded = YES;
}
@end

@interface DiscardView : NSView
@property (strong) DiscardContext *context;
@end

@implementation DiscardView
- (NSTextInputContext *)inputContext { return self.context; }
@end

static bool discard(uint64_t host, TextView *view, bool adopt) {
    HostEvent events[4];
    UiImeCursor active = { .active = 1 };
    UiImeCursor inactive = {0};
    DiscardView *proxy = [[DiscardView alloc] initWithFrame:NSZeroRect];
    proxy.context = [[DiscardContext alloc] initWithClient:view];
#ifdef TEST_BOUND_IME
    blood_mac_receipt_hold_edits(host, 0, 0, adopt ? 3 : 4);
#endif
    [view setMarkedText:@"drop" selectedRange:NSMakeRange(0, 4)
        replacementRange:NSMakeRange(NSNotFound, 0)];
    ui_shell_test_set_theme_views(host, NULL, NULL, NULL, (__bridge void *)proxy, false);
    uint64_t result = adopt ? blood_ui_adopt(host) : blood_ui_set_ime_cursor(host, &inactive, 1);
    ui_shell_test_set_theme_views(host, NULL, NULL, NULL, NULL, true);
    CHECK(result == (adopt ? host : 1));
    CHECK(proxy.context.discarded && proxy.context.pendingBytes == 0);
    CHECK(![view hasMarkedText]);
    uint64_t count = blood_ui_poll(host, 0, events, 4);
    CHECK(count == (adopt ? 2 : 0));
    if (adopt) CHECK(events[0].kind == 2 && events[1].kind == UI_EV_FOCUS);
    CHECK(blood_ui_set_ime_cursor(host, &active, 1) == 1);
    return fresh_commit(host, view);
}

bool ui_shell_test_async_wakes(void);

int main(void) {
    @autoreleasepool {
        uint64_t host = blood_ui_open(240, 120, (const uint8_t *)"ime", 3,
                                      UI_WINDOW_HEADLESS_DAEMON | UI_WINDOW_SCALE_1X);
        if (!host) return 2;
        TextView *view = [[NSClassFromString(@"UiMetalView") alloc] initWithFrame:NSZeroRect];
        view.shellHandle = host;
        UiImeCursor active = { .active = 1 };
        bool ok = view && blood_ui_set_ime_cursor(host, &active, 1);
#ifdef TEST_BOUND_IME
        ok = ok && rebind(host, view, 0, 1) && rebind(host, view, 1, 0)
                && rebind(host, view, 1, 2);
#endif
        ok = ok && accept_once(host, view)
                  && resume_then_cancel(host, view) && full_inbox(host, view)
                  && discard(host, view, true) && discard(host, view, false);
        if (blood_ui_close(host)) return 2;
        if (!ok) return 1;
        if (!ui_shell_test_async_wakes()) return 3;
        puts("Unmark, discard and async wakes passed");
        return 0;
    }
}
