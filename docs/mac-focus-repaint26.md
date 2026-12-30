# One Down across a Mac focus repaint

**Wait for the focus repaint to be accepted.** On the [Vein Mac receipt stage](../patches/blood-v0.0.26-mac-receipts.patch#L128-L136), the first AppKit query can already identify the new owner while its next drawable is in flight. A Down routed in that interval is discarded. The [#265 fixture](mac-active26.md) waited for a later sort update. [#267](https://github.com/pyro-swift/vein-ui/issues/267) finds that the sort is unnecessary. A second, unrelated repaint can reopen the same gap even if focus stays put.

## Results

The [widget-free consumer](../fixtures/blood26-mac-hierarchy/repaint/main.blood) transfers one Down binding from a list to its enclosing group. The [observer](../fixtures/blood26-mac-hierarchy/repaint/observer.m) checks the owned key window and its focused AppKit object. The sort button has its own Down binding and a separate counter. The active stage exposes row 42 then row 41. The other profiles expose the list then the group. Keyboard ownership is identical.

Each cell counts callbacks for the named owner in **three AppKit trials / three native inbox trials**. Each trial posts one Down. In [108 trials](../evidence/blood26-mac-focus-repaint/measurements.txt#L60-L107), no key produced duplicate callbacks. Only the two receipt profiles passed the check for zero deliveries to a different owner.

| Point of posting | Owner counted | Stock | Receipts | Receipts + hierarchy + active |
|---|---|---:|---:|---:|
| First query of the wrapper | Wrapper | 3 / 3 | 0 / 0 | 0 / 0 |
| First subsequent focus paint accepted | Wrapper | 3 / 3 | 3 / 3 | 3 / 3 |
| Same owner, sort update submitted | Wrapper | 3 / 3 | 0 / 0 | 0 / 0 |
| Same owner, sort update accepted | Wrapper | 3 / 3 | 3 / 3 | 3 / 3 |
| Post, then focus the header before polling | Wrapper | 0 / 0 | 0 / 0 | 0 / 0 |
| Same post before focus moves | Header | 3 / 3 | 0 / 0 | 0 / 0 |
| Fresh Down after header focus settles | Header | 3 / 3 | 3 / 3 | 3 / 3 |

The [original header had no Down binding](../evidence/blood26-mac-focus-repaint/measurements.txt#L36-L58), so its silence could not establish rejection. In the revised `leave` trial, [stock delivered the queued key to the new button](../evidence/blood26-mac-focus-repaint/measurements.txt#L210-L232) in all six cases. The button received no such deliveries in the twelve staged cases. The separate `header` trial verifies that a [fresh Down reaches that same button generation](../evidence/blood26-mac-focus-repaint/measurements.txt#L179-L208) exactly once, with no wrapper action.

These results compare the owner at posting to the eventual recipient. Blood [timestamps an AppKit key at dequeue][clock], after the focus request in this trial. The [native inbox control][enqueue] timestamps and enqueues the key before the request. Both producers gave the same outcome. The AppKit result alone cannot establish when Blood first admitted the key.

Stock [resolves focus in the draw][resolve] and [publishes on encoding][publish]. Its paint control requests a same-owner redraw. Its two sort points coincide. Stock provides logical stamps only. Both staged profiles use the [accepted-frame observer](../patches/blood-v0.0.26-mac-accepted-frame.patch#L5-L12) with the ordinary onscreen Runner.

## What refused the key

1. Blood [confirms the displayed route, activates the new target and requests paint][confirm]. The [Runner steps before polling][next]. Vein [pushes accessibility on acceptance](../patches/blood-v0.0.26-mac-receipts.patch#L101-L121) and [clears the presentation time and arms the next submission](../patches/blood-v0.0.26-mac-receipts.patch#L148-L160).
2. In the [active trace](../evidence/blood26-mac-focus-repaint/measurements.txt#L109-L138), window 1, device 1 and layer 1 accepted revision 5. The wrapper's [live control pick][confirm] had generation 9. AppKit returned row 41. The latest [route revision][prepare] was already 6, its [prepared stamp cleared][submit], and `Session.has_work()` was false. The next turn still showed 5 and zero actions. Revision 6 then arrived with generation 9. In a fresh trial, posting after the corresponding paint reached the wrapper once.
3. The [AppKit producer](../fixtures/blood26-mac-hierarchy/keyboard.h) posts a nonrepeat key-down and key-up. Blood [translates named keys][named] while draining the AppKit queue. The separate [Window.post_event control][enqueue] requires successful inbox insertion. It bypasses AppKit translation. Both use Blood's [ordinary drain][drain]. Neither calls the reducer directly.
4. The [Runner consumes the event position][route], synchronizes receipts and [skips refused events](../patches/blood-v0.0.26-mac-receipts.patch#L286-L302). For a key, `mac_can_route` requires a live identity, focused window, no pending submission, positive accepted presentation time and event timestamp at least that time. The observed overlap fails that predicate. A later receipt cannot resurrect the key.

This explains the [earlier failing assertion](../evidence/blood26-mac-focus-repaint/measurements.txt#L13-L34). Treating AX readiness as input readiness was a test error. The [checked enqueue during a same-owner repaint](../evidence/blood26-mac-focus-repaint/measurements.txt#L140-L178) also demonstrates a usability limitation of the current policy. The refusal follows from the observed frames and source. The diagnostic does not expose an individual AppKit inbox insertion, private branch log or exact translated key timestamp.

## Decision and replay

For this test, require the same window and owner generation, a later accepted control stamp matching the latest revision and no further pending work. Check again at routing. A new submission can intervene. Keep the ordinary host checks intact. Lossless navigation during paints remains unqualified. If required, investigate scheduling at Vein's Mac Runner before arming a same-owner repaint. Require one delivery in the unchanged-owner case and zero stale, blurred, replaced or redirected deliveries before changing policy. Keep retries and event caches out of Kit. No host workaround ships here.

On 2026-12-30 UTC the [gate](../scripts/mac-focus-repaint26.sh) used macOS 26.5.2 (25F84), arm64 Metal at 2×, [Blood 0.0.26][blood] compiler `26b18274` and store `33f2e756`. Use the [verified pin](toolchains.md) on an interactive Mac.

```sh
shasum -a 256 -c evidence/blood26-mac-active/inputs.sha256
shasum -a 256 -c evidence/blood26-mac-focus-repaint/inputs.sha256
scripts/run-mac-onscreen-gates.sh "$pin" --focus-repaint
scripts/run-mac-onscreen-gates.sh "$pin" --active
scripts/check-invariants.sh
```

The gate prints the directory containing full logs and per-trial summaries. It fails if the intended overlap is missing. Review that timing before attributing a failure to delivery. The original active gate also [passed](../evidence/blood26-mac-focus-repaint/measurements.txt#L348-L356). No physical keyboard, reader speech, external AX client, Windows, Linux or Web behavior was qualified.

[blood]: https://github.com/anomalyco/blood/tree/5e39bf1df33b6f948a10ad29dc8060682bf0233d
[resolve]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/step.blood#L710-L733
[publish]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/routing/routes.blood#L661-L669
[confirm]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/routing/routes.blood#L689-L716
[next]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L2616-L2633
[prepare]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/routing/routes.blood#L491-L498
[submit]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/routing/routes.blood#L625-L635
[clock]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3346-L3364
[named]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3658-L3671
[enqueue]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3126-L3137
[drain]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3714-L3744
[route]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L1879-L1887
