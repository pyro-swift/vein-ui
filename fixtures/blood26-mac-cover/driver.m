#import <AppKit/AppKit.h>
#import <QuartzCore/CAMetalLayer.h>
#include <math.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

extern void *blood_mac_nswindow(uint64_t host);
uint8_t cover_periodic(void);
void cover_draw(uint64_t value);
void cover_turn(uint64_t host, uint64_t value, uint8_t paused);
void cover_finish(uint64_t host);
uint64_t cover_submit(void);
void cover_result(double time, uint64_t value);
void cover_accept(uint64_t time);
void blood_mac_cover_published(void);
void blood_mac_cover_retry(uint8_t settled);

typedef struct {
    uint64_t turns, samples, draws, submits, zeros, positives, retries, timeouts, accepts;
} Counts;
static Counts now, prev;
static _Atomic uint64_t zeros, positives;
static uint64_t host, drawn, submitted, start, accepted, keyChanges, delayed;
static NSWindow *sibling;
static id becameKey, changed;
static BOOL periodic, paused, closing;
static const char *phase = "warmup";

#define CHECK(x) do { if (!(x)) { fprintf(stderr, "FAIL %s line %d: %s\n", phase, __LINE__, #x); _Exit(3); } } while (0)

static uint64_t clockNS(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW); }
static NSWindow *owned(void) {
    NSWindow *w = (__bridge NSWindow *)blood_mac_nswindow(host);
    CHECK(NSThread.isMainThread && w && [w.title isEqualToString:@"Vein cover"]);
    return w;
}

static NSView *metal(NSView *view) {
    if ([view.layer isKindOfClass:CAMetalLayer.class] && ((CAMetalLayer *)view.layer).device) return view;
    for (NSView *child in view.subviews) {
        NSView *found = metal(child);
        if (found) return found;
    }
    return nil;
}

static long long axValue(NSWindow *w) {
    NSView *view = metal(w.contentView);
    CHECK(view);
    id<NSAccessibility> text = view.accessibilityChildren.firstObject;
    NSString *value = text.accessibilityValue;
    if (![value hasPrefix:@"Sample "]) return -1;
    return [value substringFromIndex:7].longLongValue;
}

static void checkpoint(void) {
    NSWindow *w = owned();
    now.zeros = atomic_load(&zeros);
    now.positives = atomic_load(&positives);
    fprintf(stderr, "interval %s us=%llu start_ns=%llu key=%d sibling=%d visible=%d exposed=%d paused=%d width=%.0f value=%llu ax=%lld turns=%llu samples=%llu draws=%llu submits=%llu zero=%llu positive=%llu retries=%llu timeout=%llu accepts=%llu\n",
        phase, (clockNS() - start) / 1000, start, w.keyWindow, sibling.keyWindow, w.visible,
        !!(w.occlusionState & NSWindowOcclusionStateVisible), paused, w.contentView.bounds.size.width,
        now.samples, axValue(w), now.turns-prev.turns, now.samples-prev.samples, now.draws-prev.draws,
        now.submits-prev.submits, now.zeros-prev.zeros, now.positives-prev.positives,
        now.retries-prev.retries, now.timeouts-prev.timeouts, now.accepts-prev.accepts);
    CHECK(!keyChanges);
    prev = now;
    start = clockNS();
}

static void after(unsigned ms, dispatch_block_t next) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, ms * NSEC_PER_MSEC), dispatch_get_main_queue(), next);
}

static void moveCover(BOOL partial) {
    NSRect f = owned().frame;
    [sibling setFrameOrigin:NSMakePoint(f.origin.x + (partial ? 170 : -80), f.origin.y - 65)];
}

static void closeCovered(void) {
    checkpoint();
    phase = "closing";
    moveCover(NO);
    after(350, ^{
        checkpoint();
        CHECK(!owned().keyWindow && sibling.keyWindow && !(owned().occlusionState & NSWindowOcclusionStateVisible));
        closing = YES;
        [owned() performClose:nil];
    });
}

static void uncover(void) {
    checkpoint();
    phase = "uncover";
    [sibling setFrameOrigin:NSMakePoint(NSMaxX(owned().frame) + 10, NSMinY(owned().frame))];
    after(1100, ^{ closeCovered(); });
}

static void partial(void) {
    if (!periodic) { closeCovered(); return; }
    checkpoint();
    phase = "order-out";
    moveCover(NO);
    [owned() orderOut:nil];
    after(750, ^{
        checkpoint();
        CHECK(paused && !owned().visible);
        phase = "hidden";
        after(1100, ^{
            checkpoint();
            phase = "restore";
            [owned() orderWindow:NSWindowBelow relativeTo:sibling.windowNumber];
            after(710, ^{
                checkpoint();
                CHECK(!paused && owned().visible);
                phase = "restored";
                after(1100, ^{ uncover(); });
            });
        });
    });
}

static void resize(void) {
    checkpoint();
    phase = "resize";
    [owned() setContentSize:NSMakeSize(350, 180)];
    after(350, ^{
        checkpoint();
        phase = "resized";
        after(1100, ^{
            checkpoint();
            phase = "partial";
            moveCover(YES);
            after(1050, ^{ partial(); });
        });
    });
}

static void cover(void) {
    checkpoint();
    phase = "cover";
    moveCover(NO);
    [sibling makeKeyAndOrderFront:nil];
    after(350, ^{
        checkpoint();
        phase = "covered";
        after(1100, ^{ resize(); });
    });
}

uint8_t cover_periodic(void) {
    start = clockNS();
    const char *mode = getenv("COVER_MODE");
    periodic = mode && !strcmp(mode, "periodic");
    return periodic;
}

void cover_draw(uint64_t value) { now.draws++; drawn = value; }

void cover_turn(uint64_t owner, uint64_t value, uint8_t stopped) {
    CHECK(!host || owner == host);
    host = owner;
    now.turns++;
    if (value != now.samples) {
        CHECK(periodic && value == now.samples + 1);
        fprintf(stderr, "sample %s value=%llu ns=%llu\n", phase, value, clockNS());
        now.samples = value;
    }
    paused = stopped;
    if (sibling) return;
    sibling = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 540, 340)
        styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
    sibling.releasedWhenClosed = NO;
    CHECK(sibling.opaque);
    changed = [NSNotificationCenter.defaultCenter addObserverForName:NSWindowDidChangeOcclusionStateNotification
        object:owned() queue:nil usingBlock:^(NSNotification *note) {
            NSWindow *w = note.object;
            if (!(w.occlusionState & NSWindowOcclusionStateVisible)) delayed = host;
            fprintf(stderr, "occlusion %s exposed=%d us=%llu\n", phase,
                !!(w.occlusionState & NSWindowOcclusionStateVisible), (clockNS()-start)/1000);
        }];
    after(1140, ^{
        [owned() center];
        checkpoint();
        phase = "exposed";
        fprintf(stderr, "Host=%llu scale=%.1f\n", host, owned().backingScaleFactor);
        becameKey = [NSNotificationCenter.defaultCenter addObserverForName:NSWindowDidBecomeKeyNotification
            object:owned() queue:nil usingBlock:^(__unused NSNotification *note) { keyChanges++; }];
        after(1100, ^{ cover(); });
    });
    after(17000, ^{ fprintf(stderr, "FAIL watchdog\n"); _Exit(4); });
}

// Diagnostic copies only. Metal handlers never touch window or Runner state.
uint64_t cover_submit(void) {
    CHECK(NSThread.isMainThread);
    now.submits++;
    submitted = drawn;
    if (now.submits == prev.submits + 1)
        fprintf(stderr, "submit %s value=%llu us=%llu\n", phase, submitted, (clockNS()-start)/1000);
    return submitted;
}
void cover_result(double time, uint64_t value) {
    // Match the receipt stage's llround at half nanoseconds. %.0f can round to even.
    double ns = time * 1e9;
    uint64_t presented = isfinite(ns) && ns > 0 && ns < 0x1p63 ? (uint64_t)llround(ns) : 0;
    if (!presented) atomic_fetch_add(&zeros, 1);
    else {
        atomic_fetch_add(&positives, 1);
        fprintf(stderr, "drawable value=%llu presented_ns=%llu\n", value, presented);
    }
}
void blood_mac_cover_retry(uint8_t settled) {
    now.retries++;
    if (!settled) now.timeouts++;
}
void cover_accept(uint64_t time) {
    CHECK(accepted < time && NSThread.isMainThread);
    accepted = time;
    now.accepts++;
    uint64_t received = clockNS();
    fprintf(stderr, "accept %s value=%llu current=%llu previous_ax=%lld us=%llu ns=%llu\n",
        phase, submitted, now.samples, axValue(owned()), (received-start)/1000, received);
}

void blood_mac_cover_published(void) {
    long long value = axValue(owned());
    CHECK(value == (long long)submitted);
    fprintf(stderr, "publish %s ax=%lld ns=%llu\n", phase, value, clockNS());
}

void cover_finish(uint64_t owner) {
    CHECK(owner == delayed && owner == host && closing && !blood_mac_nswindow(host));
    [NSNotificationCenter.defaultCenter removeObserver:becameKey];
    [NSNotificationCenter.defaultCenter removeObserver:changed];
    [sibling close];
    fprintf(stderr, "Closed covered key_changes=%llu\n", keyChanges);
}
