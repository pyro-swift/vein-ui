# Waking a restored Mac window on Blood 0.0.26

[Vein #274](https://github.com/pyro-swift/vein-ui/issues/274) concerns an ordinary standard window that stops declaring its periodic work while hidden. **Opt in only for the qualified Mac Runner.** The existing [visibility package](../host_mac/visibility/) can ask Blood for a single return from its normal wait. It needs no upstream patch, second scheduler or file descriptor.

## Consumer contract

Use [the same workspace member and provider as sampling](mac-visibility26.md). The [independent consumer](../fixtures/blood26-mac-restore/main.blood) and its [opt-in policy](../fixtures/blood26-mac-restore/armed.blood) demonstrate the boundary. Keep the handle and provider private to the native host.

1. Start with the ordinary refresh subscription. After each successful `Runner.next`, obtain [the live handle][handle] on the UI thread. Discard previous session state if that handle changes. Close retires the old lifetime, including a pending request.
2. Call both functions on every return while refreshing, including when shown. A shown window cancels a pending request if another event returned first. Only suppress the next declaration of `Shell.every` when `vein_mac_visibility.sample(host) == .Some(false)` **and** `vein_mac_visibility.arm_restore(host)` returns true. Repeated arms for the same hidden lifetime share the request. Unknown, shown or refused means keep the normal schedule. A covered window counts as shown. Other sessions keep their own policy.
3. Resample on **every** ordinary return, including focus, input and nonblocking polls. On the first known transition back to shown, resume the subscription once. A wake carries no visibility, model change, input, draw request or frame authority. Intermediate state changes may coalesce. A timer already due at hide can be the turn that first observes it. Check visibility separately before doing expensive work.

## Why the normal wait needs a signal

[Blood's default single-window idle cap][cap] is 60 seconds. A second Runner window would [shorten that wait][wait] to 16 ms and mask the failure. This experiment uses one Runner window and a separate AppKit sibling. Blood [waits in AppKit's default mode][poll] and [drains its host inbox][drain]. AppKit can process the order change without returning a matching event. Both [controls](../fixtures/blood26-mac-restore/control.blood) remained inside the wait for the full two-second deadline.

An [occlusion change][occlusion] can signal that some pixels became exposed. Ordering in below a larger sibling can leave the window fully covered while [isVisible][visible] becomes true. The [notification-only trial](../evidence/blood26-mac-restore/measurements.txt#L131-L135) timed out there. A KVO trial worked on the two ordering cases, but Apple [warns against assuming observation support][kvo] for a property without an explicit guarantee. [FD readiness][fd] would still need its own producer and descriptor retirement.

The [optional bridge](../host_mac/visibility/visibility.m) registers one [main run-loop observer][create] in the default mode while waiting for a restore. It adds no timer or independently scheduled work. At [beforeWaiting][sleep] it checks the full [generation-tagged handle][table] through [Blood's borrowed lookup][lookup] and samples this window. Unrelated activity can cause checks. It cannot restore a hidden window. Zero-timeout calls and an iteration servicing a version 0 source can skip this point. This is why the consumer also samples every return.

When shown, the bridge uses [Blood's existing post_event][post] with a custom kind `0x56525354` outside the [input decoder][decode] and [FD wake kind][cap]. A successful post invalidates the observer. A [full inbox][full] already has work. The observer stays armed on refusal, with no scheduled retry. The window owns the registration and one object-specific [close notification][close]. The callback holds a weak reference to the registration. Close invalidates the observer and removes both registrations even if another party still retains the window. Destruction also invalidates and releases the observer.

## Results

The [recorded driver](https://github.com/pyro-swift/vein-ui/blob/6be0cffe93feba50786fe8de22bb06e284adb057/fixtures/blood26-mac-restore/driver.m) observes a 320 × 160 pt Metal window at 2×, a 500 × 350 pt sibling, AppKit key notifications and [WindowServer metadata for the test window][server]. It uses finite one-shot transitions. No repeating test timer, manual redraw or injected command assists the return. In the initial control the target keeps refreshing under full coverage. For the next two trials the sibling stays key throughout, even when the target comes to the front.

The [measurements](../evidence/blood26-mac-restore/measurements.txt#L22-L105) give one run per profile, timed until the first Runner return that observed a shown window. The two ordering times include the order call. The minimize clock starts at [didDeminiaturize][demini], after AppKit's 533 and 540 ms animations. These are individual observations, with a 500 ms failure limit.

| Action | Stock Blood | Receipt stage | Stock + wake | Receipts + wake |
|---|---:|---:|---:|---:|
| Order in above sibling | >2 s | >2 s | 0.999 ms | 0.861 ms |
| Order in fully covered | stopped at deadline | stopped at deadline | 1.118 ms | 1.251 ms |
| Deminiaturize | stopped at deadline | stopped at deadline | 10.183 ms | 10.917 ms |

Both opt-in runs had **two accepted wake signals and three restores**. Deminiaturizing also made the window key. The ordinary return canceled the pending observer before another post, preventing the [extra signal in the first trial](../evidence/blood26-mac-restore/measurements.txt#L137-L143). Each restored window then delivered fresh timer callbacks and draws. WindowServer still reported offscreen immediately at order-in, then confirmed onscreen at the resumed check, including the covered case. An immediate observation cannot certify presentation.

Both opt-in runs recorded **zero timer deliveries, draw callbacks, Runner returns or restores** across eight settled hidden intervals of at least 1.25 seconds. The refresh period when shown was 100 ms. Each interval began one second after requesting hide. The driver observed two sleep boundaries in the quiet ordered-out interval and 30 with six sibling title changes on each build. AppKit activity costs one visibility check per such boundary per armed window. The trace counts all checks from arm through retirement, including settling. This is bounded registration, with work proportional to host activity.

The gate checks six retirements per run despite repeated registration. Three restores and one hidden close retire the original requests. An actual miniaturization callback's saved token is refused after the same slot reopens at a new generation. On the replacement, a zero-wait poll followed by a shown observation cancels the next request. Closing it hidden retires the final one. Both closures posted zero wake signals.

## Reproduction and retirement

On a foreground Apple Silicon desktop with the [verified Blood pin](toolchains.md), allow the fixture to operate its own windows. The [serial gate](../scripts/mac-visibility26.sh) checks both two-second negative controls, the two opt-in runs, and the five original [sampling profiles](mac-visibility26.md). The [current driver](../fixtures/blood26-mac-restore/driver.m) rejects even a single Runner return during a settled hidden interval. A separate [headless test](../fixtures/blood26-mac-restore/armed.blood) on each opt-in build checks an unknown sample, then pairs a synthetic hidden sample with an arm refused for a zero handle. It requires the ordinary refresh subscription to deliver a timer message. This exercises consumer fallback without inducing an allocation failure.

```sh
scripts/run-mac-onscreen-gates.sh "$pin" --visibility
shasum -a 256 -c evidence/blood26-mac-visibility/inputs.sha256
shasum -a 256 -c evidence/blood26-mac-restore/inputs.sha256
scripts/check-invariants.sh
```

Roll back by omitting `arm_restore` and maintaining ordinary refresh. Sampling can stay enabled. On a new Blood or macOS pin, rerun both controls before enabling the bridge. Review any new native event kinds, handle lifetime and wait mode. Remove this capability when an upstream signal or the pristine Runner passes both unfocused restores, independent refresh, zero settled hidden work and retirement checks unaided.

Only the measured standard window, native app sibling and default-mode Runner are covered. No claim for panels, Spaces, modal loops, app-wide hide and unhide waking, off-main calls, forced allocation or inbox failure, physical input, pixels, scanout, CPU or GPU residency, packaged Kit behavior or other platforms. An interval with no timer deliveries or draws does not measure total process energy. Application refresh policy remains with [Kit #238](https://github.com/pyro-swift/vein-ui-kit/issues/238) and retained resources with [Vein #141](https://github.com/pyro-swift/vein-ui/issues/141).

[handle]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L685-L691
[cap]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/spec.blood#L178-L192
[wait]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L1202-L1236
[poll]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3308-L3351
[drain]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3714-L3729
[fd]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/shell.blood#L241-L269
[table]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/ui_host_table.h#L294-L306
[lookup]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L5296-L5302
[post]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3126-L3137
[decode]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/core.blood#L617-L659
[full]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L460-L475
[visible]: https://developer.apple.com/documentation/appkit/nswindow/isvisible
[occlusion]: https://developer.apple.com/documentation/appkit/nswindow/didchangeocclusionstatenotification
[kvo]: https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/KeyValueObserving/Articles/KVOBasics.html
[create]: https://developer.apple.com/documentation/corefoundation/cfrunloopobservercreatewithhandler(_:_:_:_:_:)
[sleep]: https://developer.apple.com/documentation/corefoundation/cfrunloopactivity/beforewaiting
[close]: https://developer.apple.com/documentation/appkit/nswindow/willclosenotification
[server]: https://developer.apple.com/documentation/coregraphics/cgwindowlistcopywindowinfo(_:_:)
[demini]: https://developer.apple.com/documentation/appkit/nswindow/diddeminiaturizenotification
