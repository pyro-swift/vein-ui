# Down during an outstanding Mac paint · #272

**Keep the receipt profile unchanged.** In [the experiment](https://github.com/pyro-swift/vein-ui/issues/272), reusing the displayed binding let a single Down through during a focus paint. The same probe lost two of three rapid presses and all three during an unrelated status change. A stable control can also change its action. Replaying a refused event on a later frame could invoke the wrong command.

## What the two producers delivered

Each cell counts callbacks for **one producer**. AppKit and the checked native inbox gave the same counts independently. The [recorded consumer](https://github.com/pyro-swift/vein-ui/blob/26b979d69f67d734bc33c525101d5a2d045501bb/fixtures/blood26-mac-navigation/main.blood) uses two ordinary Blood buttons and an unrelated status label. Stock [publishes when encoding][publish]. Only the two receipt builds can prove overlap with a Metal submission.

| Trial | Down posts | [Stock](../evidence/blood26-mac-navigation/stock.log) | [Receipts](../evidence/blood26-mac-navigation/ws.log) | [Probe](../evidence/blood26-mac-navigation/probe.log) |
|---|---:|---:|---:|---:|
| First focus paint | 1 | 1 | 0 | 1 |
| Same paint, rapid presses | 3 | 3 | 0 | 1 |
| Status label rebuild | 1 | 1 | 0 | 0 |
| Same rebuild, rapid presses | 3 | 3 | 0 | 0 |
| Settled, rapid presses | 3 | 3 | 3 | 3 |
| Rebind Down on the same button | 1 | 1 new action | 0 | 0 |
| Move the same button | 1 | 1 | 0 | 0 |
| Post before transferring focus to the second button | 1 | 1 second button | 0 | 0 |
| Post before removing the first button | 1 | 0 | 0 | 0 |
| Blur queued first | 1 | 1 | 0 | 0 |
| Post before resizing | 1 | 1 | 0 | 0 |
| Close before polling | 1 | 0 | 0 | 0 |

After acceptance, a fresh key invoked the [changed action](../evidence/blood26-mac-navigation/probe.log#L43-L52), [second button](../evidence/blood26-mac-navigation/probe.log#L61-L70) and [remounted first button](../evidence/blood26-mac-navigation/probe.log#L71-L82) once each per profile and producer. The remount changed generation from 20 to 22 in the linked example. The former native handle rejected a new post after close and again after replacement.

The [checker](../fixtures/blood26-mac-navigation/check.py) joins each displayed control stamp to its session, window, device, layer, serial, backing and presentation time. In the [AppKit burst](../evidence/blood26-mac-navigation/probe.log#L11-L18), generation 6 had revision 9 at posting and after polling. Revision 10 was submitted. Its presentation time was later than the end of posting. Only one callback ran, even after revision 11 settled. The [inbox burst](../evidence/blood26-mac-navigation/probe.log#L110-L117) also lost two presses. No trial reposts a key. A timeout or missing overlap fails the run.

## Why the distinction matters

1. [Runner.next][turn] steps before polling. [Runner.send][send] can apply a focus command before polling. The [receipt stage](../patches/blood-v0.0.26-mac-receipts.patch#L128-L161) clears its presentation time on submission. [Routing][consume] consumes each event position before [rejecting an ineligible event](../patches/blood-v0.0.26-mac-receipts.patch#L286-L302). Merely polling before the next submission cannot recover a key posted after that submission.
2. The [isolated probe](../patches/blood-v0.0.26-mac-navigation-probe.patch) admits only an unmodified Down or repeat against the original displayed stamp. It checks the last accepted focused pick and rectangle, current identity, event time, no further session work, a focus-owned binding and shared message storage across both frames. It excludes fields, preedit, modal and occluded cases. A [paint can share bindings][blocks]. A rebuild rotates storage even for a status-only change. After the first callback the [work check][work] can also refuse further presses.
3. Removing the storage check would lack proof. [View.on_key][bind] identifies an owner, key and modifiers. The [membership fingerprint][hash] omits the opaque message. [Key resolution][owned] uses the displayed binding and live admission. In the [independent Scene test](../fixtures/blood26-mac-navigation/identity_tests.blood), the full target, focus and rectangle survived, yet a Down routed before confirmation invoked 1 when the new declaration specified 2. A fresh Down then invoked 2. Dropping the third declaration kept 2. See the [initial failed assertion](../evidence/blood26-mac-navigation/measurements.txt#L51-L54) and [three replays](../evidence/blood26-mac-navigation/measurements.txt#L12-L24). This direct Scene test deliberately bypasses Runner rejection.
4. [AppKit posts](../fixtures/blood26-mac-hierarchy/keyboard.h) are Down/up pairs. Blood [timestamps at dequeue][clock] and [translates the named key][named]. [Window.post_event][post] checks native insertion and timestamps it before the model transition. The third inbox Down carries the repeat flag. The AppKit trial observes posting and callbacks, without an individual inbox receipt or an exact translation time. Blur is a queued lifecycle event. Stale and dropped receipts use the [deterministic controls](../fixtures/blood26-mac-receipts/receipt_tests.blood), without forcing a real Metal failure. A preliminary second-window resize requested its original width. The [rejected run](../evidence/blood26-mac-navigation/measurements.txt#L56-L65) kept the same layer. The [corrected run](../evidence/blood26-mac-navigation/probe.log#L190-L198) requires a changed layer.

The [current replay](../fixtures/blood26-mac-navigation/main.blood) pairs each transition with its post count and checks the results against the same independent Python expectations. An additional [headless probe](../fixtures/blood26-mac-navigation/probe/navigation_tests.blood) submits a focus paint and verifies that the route admits a current Down, rejects an earlier timestamp, a different layer or a stale submission, then refuses the same key after a drop. This checks route admission without simulating a Metal failure.

## Missing contract and replay

Blood needs to identify a focus-owned binding that remains semantically valid across declarations, including a way to invalidate it when the opaque action changes. Its ordered route needs to retain the exact event's original authority until the matching submission settles, consume it once and reject any intervening change of focus, eligibility, binding, geometry or host lifetime. A key code and timestamp alone [cannot identify retries](key-queue26.md). Keep this decision with Blood's input owner. Keep Kit free of replay logic.

On [macOS 26.5.2 arm64, 2×, pinned Blood 0.0.26](../evidence/blood26-mac-navigation/measurements.txt#L1-L10), run from the Vein root with the [verified pin](toolchains.md). The probe applies to a disposable copy after the accepted-frame tracer. Discard it to roll back. No consumer or shared stage selects it.

```sh
shasum -a 256 -c evidence/blood26-mac-navigation/inputs.sha256
python3 fixtures/blood26-mac-navigation/check.py evidence/blood26-mac-navigation
scripts/run-mac-onscreen-gates.sh "$pin" --navigation
scripts/mac-key-queue26.sh "$pin"
scripts/check-invariants.sh
```

The result covers synthetic input to owned windows. Physical input, IME, accessibility, other platforms and the Kit E01 journey remain unqualified here. The passing gate reproduces the losses.

[publish]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/routing/routes.blood#L661-L669
[turn]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L2616-L2633
[send]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L2536-L2568
[consume]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L1879-L1887
[blocks]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/routing/routes.blood#L23-L95
[work]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/session/session.blood#L68-L85
[bind]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/view.blood#L3250-L3269
[hash]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/step.blood#L652-L676
[owned]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/step.blood#L4072-L4093
[clock]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3346-L3364
[named]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3658-L3671
[post]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3126-L3137
