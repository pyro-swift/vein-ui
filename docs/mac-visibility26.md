# Ordinary window visibility on macOS

[Engine #253](https://github.com/pyro-swift/vein-ui/issues/253) answers a scheduling question for one lifetime of an ordinary Blood window. An unfocused window covered by another window may still need application updates. Minimizing it should let that window pause independently.

On stock Blood 0.0.26 and on the Mac receipt stage, `Runner.window(.First)` returned the same 210 × 120 pt, 2×, unfocused `WindowInfo` and `Runner.window_handle(.First)` stayed unchanged across that minimize. The fixture verified both native states. `WindowKind.visible` is a declaration. `Runner.is_open` includes minimized windows.

Blood already has the necessary native lookup. The optional [Mac package](../host_mac/visibility/) calls `blood_mac_nswindow` with the full generation-tagged handle. Blood checks its live host table and returns a reference scoped here to one autorelease pool. Sampling holds no window, notification, cache, timer or additional event loop. The separate [one-shot restore request](mac-restore26.md) is opt-in. Neither needs a Blood patch.

| Result of `vein_mac_visibility.sample(host)` | Meaning for standard windows and ordinary floating panels |
|---|---|
| `.Some(true)` | Shown, even if unfocused or covered |
| `.Some(false)` | Ordered out, minimized or hidden with the application |
| `.None` | No current native evidence. Includes zero before opening, retired handles and no native window. The adapter also refuses off-main-thread reads. |

The observation is instantaneous. Sample after the ordinary reveal turn. An existing window still ordered out during a deferred reveal can read hidden. A close ends its lifetime even if a new window uses the same key, title and host table slot. The [native test driver](../fixtures/blood26-mac-visibility/observer.m) captures the original generation on an actual `NSWindowDidMiniaturizeNotification` and delivers that token to the [test](../fixtures/blood26-mac-visibility/observed.blood) after replacement. Sampling the old token returns unknown. The replacement stays shown.

## Adoption by a private Kit adapter

1. Add `host_mac/visibility` as a macOS workspace member and `Dep { name: "vein_mac_visibility", allow_ffi: true }` to the native root. Provide `vein_mac_visibility.Host` alongside the selected Blood services. Keep both the provider and the handle out of application UI types.
2. After `Runner.next` returns, bind each session to `r.window_handle(key)`. Clear the prior observation when the handle changes. Retire the session and its pending work on close. Treat a queued notification only as a reason to sample its original handle, rejecting a mismatch with the live lifetime before dispatch. Never reassign work by key alone or persist native handles across sessions.
3. In the existing change and refresh path, replace the Mac single-window search with `vein_mac_visibility.sample(session_handle)`. Emit one `WindowEvent.Visibility(shown)` per known transition. Suppress that session's application refresh only on known hidden. With sampling alone, preserve the existing refresh wake so restoration can be observed. For a standard window on the qualified Mac Runner, follow the [restore contract](mac-restore26.md) before removing its periodic subscription. On unknown, emit no visibility event and keep normal refresh. An idle application without wakes observes changes on its next ordinary turn. There is no guarantee of delivery for every intermediate transition.
4. Before promoting this in Kit, replay two sessions with refresh and event counters. Check no hidden sampling, continued sibling updates, one resume on restore and no stale delivery. Kit integration and scheduling policy are outside this engine fixture.

## Evidence and retirement

Run on Apple Silicon with an interactive desktop and the [verified 0.0.26 pin](toolchains.md). Let the fixture use its own windows in the foreground. The replay briefly hides and restores its own application.

```sh
scripts/run-mac-onscreen-gates.sh "$pin" --visibility
shasum -a 256 -c evidence/blood26-mac-visibility/inputs.sha256
```

The [measurements](../evidence/blood26-mac-visibility/measurements.txt) cover two same-title standard windows and a non-key floating panel. The stock and receipt-only controls require the exact unchanged `WindowInfo` across covered and minimized states (exit 5). With the package, stock, receipts and [receipts plus hierarchy](mac-hierarchy26.md) each check 30 observations including startup, application hide, restore, independent panel hide, removal, replacement and shutdown. The 10 ms idle bound belongs exclusively to the finite test driver.

On a Blood upgrade, review the native lookup and compare any upstream lifetime-scoped observation against these same AppKit transitions. A change to the baseline fails the control for review. Remove the package when the upstream path passes all checks without it. To roll back, omit the member and provider, return unknown and keep ordinary refresh enabled.

**Limits.** Only the recorded macOS AppKit and Metal window states are qualified. Headless, off-thread rejection, overlay HUDs, full-screen Spaces, Windows, Linux and Web lack matching evidence. Use unknown on unqualified paths. This result grants no presentation or input authority. It measures neither display scanout nor zero work at rest. Existing [idle and hidden disarm](pacing-motion.md), [60 settled ticks](framework-exam-budgets.md) and [resource accounting](resource-gauges.md) checks still apply. Measure wakeups, redraws, submissions, retained backing, in-flight ownership, process footprint and GPU residency through hide, restore and teardown before changing retention policy. A hidden sample alone cannot retire a lease or prove reclamation.
