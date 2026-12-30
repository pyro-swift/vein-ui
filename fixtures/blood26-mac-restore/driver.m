#import <AppKit/AppKit.h>
#import <QuartzCore/CAMetalLayer.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

extern void *blood_mac_nswindow(uint64_t host);
uint8_t restore_hidden(uint64_t host);
void restore_turn(uint64_t host, uint64_t timers, uint64_t restores, uint8_t paused);
void restore_draw(void);
uint64_t restore_finish(uint64_t host);

typedef struct { uint64_t turns, timers, draws, restores; } Counts;
enum { Front, Behind, Miniature, Shutdown };
static const char *const names[] = {"front", "behind", "minimize", "shutdown"};
static Counts now, before;
static NSWindow *sibling;
static CFRunLoopObserverRef meter;
static id mini, demini, becameKey;
static uint64_t delayed, quietStart, boundaries, quiet;
static uint64_t owner, restoredAt;
static unsigned phase, keyChanges, siblingChanges;
static BOOL stopped, closing;

#define CHECK(test) do { if (!(test)) { fprintf(stderr, "FAIL %s line %d: %s\n", names[phase], __LINE__, #test); _Exit(3); } } while (0)

static void after(int ms, dispatch_block_t block) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, ms * NSEC_PER_MSEC), dispatch_get_main_queue(), block);
}

static NSWindow *owned(void) {
    NSWindow *w = (__bridge NSWindow *)blood_mac_nswindow(owner);
    CHECK(w && [w.title isEqualToString:@"Vein restore"] && NSThread.isMainThread);
    return w;
}

static BOOL hasMetal(NSView *view) {
    if ([view.layer isKindOfClass:CAMetalLayer.class]) return ((CAMetalLayer *)view.layer).device != nil;
    for (NSView *child in view.subviews) if (hasMetal(child)) return YES;
    return NO;
}

// WindowServer metadata for this fixture's own ID only. No screen capture.
static BOOL onscreen(NSWindow *w) {
    NSArray *windows = CFBridgingRelease(CGWindowListCopyWindowInfo(
        kCGWindowListOptionIncludingWindow, (CGWindowID)w.windowNumber));
    NSDictionary *info = windows.firstObject;
    if (!info) return NO;
    CHECK([info[(__bridge NSString *)kCGWindowOwnerPID] intValue] == NSProcessInfo.processInfo.processIdentifier);
    return [info[(__bridge NSString *)kCGWindowIsOnscreen] boolValue];
}

static void report(const char *point) {
    NSWindow *w = owned();
    CHECK(hasMetal(w.contentView));
    fprintf(stderr, "%s %s key=%d sibling_key=%d visible=%d mini=%d exposed=%d onscreen=%d key_changes=%u scale=%.1f turns=%llu timers=%llu draws=%llu restores=%llu\n",
        names[phase], point, w.keyWindow, sibling.keyWindow, w.visible, w.miniaturized,
        !!(w.occlusionState & NSWindowOcclusionStateVisible), onscreen(w), keyChanges, w.backingScaleFactor,
        now.turns, now.timers, now.draws, now.restores);
}

uint8_t restore_hidden(uint64_t host) {
    CHECK(host && (!owner || host == owner));
    owner = host;
    NSWindow *w = owned();
    return !w.visible || w.miniaturized || NSApp.hidden;
}

static void hide(void);

static void resumed(void) {
    report("resumed");
    CHECK(!stopped && !restore_hidden(owner) && onscreen(owned()));
    CHECK(now.restores == before.restores + 1 && now.timers > before.timers && now.draws > before.draws);
    if (phase != Miniature) CHECK(!keyChanges && !owned().keyWindow && sibling.keyWindow);
    if (phase == Behind) CHECK(!(owned().occlusionState & NSWindowOcclusionStateVisible));
    phase++;
    hide();
}

static void restore(void) {
    report("settled");
    CHECK(stopped && restore_hidden(owner) && sibling.keyWindow && !onscreen(owned()));
    uint64_t elapsed = (clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - quietStart) / 1000;
    fprintf(stderr, "%s interval_us=%llu sibling_changes=%u waits=%llu turns=%llu timers=%llu draws=%llu restores=%llu\n",
        names[phase], elapsed, siblingChanges, boundaries - quiet, now.turns - before.turns,
        now.timers - before.timers, now.draws - before.draws, now.restores - before.restores);
    CHECK(elapsed >= 1150000 && siblingChanges == (phase == Behind ? 6u : 0u));
    if (phase != Miniature) CHECK(!keyChanges);
    CHECK(now.turns == before.turns);
    CHECK(now.timers == before.timers && now.draws == before.draws && now.restores == before.restores);
    if (phase == Shutdown) {
        closing = YES;
        [owned() performClose:nil];
        return;
    }
    restoredAt = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    if (phase == Miniature) {
        demini = [NSNotificationCenter.defaultCenter addObserverForName:NSWindowDidDeminiaturizeNotification
            object:owned() queue:nil usingBlock:^(__unused NSNotification *note) {
                uint64_t start = restoredAt;
                restoredAt = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
                fprintf(stderr, "deminiaturize animation_us=%llu\n", (restoredAt - start) / 1000);
                [NSNotificationCenter.defaultCenter removeObserver:demini];
                demini = nil;
            }];
        [owned() deminiaturize:nil];
    } else if (phase == Behind) [owned() orderWindow:NSWindowBelow relativeTo:sibling.windowNumber];
    else [owned() orderFront:nil];
    report(phase == Miniature ? "requested" : "shown");
    if (phase != Miniature) CHECK(!restore_hidden(owner) && !owned().keyWindow && sibling.keyWindow);
    unsigned trial = phase;
    after(2000, ^{
        if (trial != phase) return;
        report("timeout");
        CHECK(!restore_hidden(owner) && sibling.keyWindow && !owned().keyWindow && onscreen(owned()));
        CHECK(phase == Front && !keyChanges && now.turns == before.turns);
        fprintf(stderr, "No Runner turn within 2s after non-key restore\n");
        _Exit(5);
    });
}

static void hide(void) {
    CHECK(!restore_hidden(owner));
    [sibling makeKeyAndOrderFront:nil];
    keyChanges = siblingChanges = 0;
    if (phase == Miniature) {
        uint64_t generation = owner;
        mini = [NSNotificationCenter.defaultCenter addObserverForName:NSWindowDidMiniaturizeNotification
            object:owned() queue:nil usingBlock:^(__unused NSNotification *note) {
                delayed = generation;
                [NSNotificationCenter.defaultCenter removeObserver:mini];
                mini = nil;
            }];
        [owned() miniaturize:nil];
    } else [owned() orderOut:nil];
    after(1000, ^{
        report("paused");
        CHECK(restore_hidden(owner) && stopped && sibling.keyWindow);
        CHECK(owned().miniaturized == (phase == Miniature));
        before = now;
        quietStart = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
        quiet = boundaries;
        if (phase == Behind) {
            for (int i = 1; i <= 6; i++) {
                after(i * 100, ^{
                    sibling.title = [NSString stringWithFormat:@"Sibling %d", i];
                    siblingChanges++;
                });
            }
        }
        after(1200, ^{ restore(); });
    });
}

void restore_draw(void) { now.draws++; }

void restore_turn(uint64_t host, uint64_t timers, uint64_t restores, uint8_t paused) {
    CHECK(owner == host);
    now.turns++;
    now.timers = timers;
    now.restores = restores;
    stopped = paused;
    if (restoredAt && !stopped) {
        uint64_t us = (clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - restoredAt) / 1000;
        fprintf(stderr, "%s first_return_us=%llu\n", names[phase], us);
        CHECK(phase != Miniature || !demini);
        CHECK(us < 500000 && now.timers == before.timers && restores == before.restores + 1);
        restoredAt = 0;
        after(550, ^{ resumed(); });
    }
    if (sibling) return;
    // Count opportunities to check a sleeping host independently of the optional bridge.
    meter = CFRunLoopObserverCreateWithHandler(NULL, kCFRunLoopBeforeWaiting, true, 0,
        ^(__unused CFRunLoopObserverRef o, __unused CFRunLoopActivity activity) { boundaries++; });
    CFRunLoopAddObserver(CFRunLoopGetMain(), meter, kCFRunLoopDefaultMode);

    sibling = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 500, 350)
        styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
    sibling.releasedWhenClosed = NO;
    becameKey = [NSNotificationCenter.defaultCenter addObserverForName:NSWindowDidBecomeKeyNotification
        object:owned() queue:nil usingBlock:^(__unused NSNotification *note) { keyChanges++; }];
    after(700, ^{
        [owned() center];
        [sibling center];
        [sibling makeKeyAndOrderFront:nil];
        before = now;
        after(650, ^{
            report("covered");
            CHECK(!restore_hidden(owner) && sibling.keyWindow && !owned().keyWindow && !stopped);
            CHECK(onscreen(owned()) && !(owned().occlusionState & NSWindowOcclusionStateVisible));
            CHECK(now.timers > before.timers && now.draws > before.draws && !now.restores);
            hide();
        });
    });
    after(20000, ^{ fprintf(stderr, "FAIL watchdog\n"); _Exit(4); });
}

uint64_t restore_finish(uint64_t host) {
    CHECK(host == owner && closing && stopped && now.restores == 3 && !blood_mac_nswindow(owner));
    [NSNotificationCenter.defaultCenter removeObserver:becameKey];
    CFRunLoopObserverInvalidate(meter);
    CFRelease(meter);
    [sibling close];
    fprintf(stderr, "Closed hidden restores=%llu\n", now.restores);
    CHECK(delayed == owner);
    return delayed;
}
