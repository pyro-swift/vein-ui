# Keyboard queue ownership on macOS · #258

**Keep ordered delivery in Blood.** One admitted Down produced one action across three polls. Two admissions produced two actions, including when their timestamps matched. Calling the dispatcher twice also produced two actions. The [Kit #209 observation](https://github.com/pyro-swift/vein-ui-kit/issues/209) is consistent with two deliveries. It gives no evidence that one physical press escaped the host queue twice.

## Where delivery is owned

[Window.post_event][post] reports successful native admission. On Mac, [the synthetic producer][producer] and [AppKit named keys][appkit] use the same [inbox][push]. Key events occupy distinct entries. The [pop operation][pop] advances the head under the inbox lock. Both [headless poll paths][headless] use it. [Window.poll_inputs_with][poll] routes only the returned count. The ordinary [Runner][runner] consumes its buffered position before routing and checks the window lifetime. An interrupted turn can [resume an unread tail][tail].

The [host event][abi] carries no delivery identity. [Repeat metadata][repeat] distinguishes a held key and [key-up][up] has a separate route. Time, key and selected row cannot identify a retry. Leave the existing keyboard navigation and focus owner intact. A transport that must retry needs a producer-assigned sequence scoped to a window lifetime, retained across retries and advanced for each new press and repeat. Blood could then reject an already consumed sequence at its ordered admission boundary. No Table, application or Vein event cache is warranted.

## Replay and measurements

Run from the Vein root on macOS arm64 with `pin` set to the [official 0.0.26 pin directory](toolchains.md#quickstart). The [gate](../scripts/mac-key-queue26.sh) runs an [independent Blood consumer](../fixtures/blood26-key-queue/queue_tests.blood) with two focusable rectangles. The consumer counts actions in its update callback. It has no Kit or engine dependency.

```sh
copy=$(mktemp -d)
git archive 51cce9699b8a078a013218c0a2b2ecb33befb67e fixtures/blood26-key-queue scripts patches | tar -x -C "$copy"
shasum -a 256 -c evidence/blood26-key-queue/inputs.sha256
"$copy/scripts/mac-key-queue26.sh" "$pin"
scripts/check-invariants.sh
```

On 2026-12-30 UTC, macOS 26.5.2 (25F84), arm64, Blood [5e39bf1][source], **6/6 synthetic tests passed on each profile**. The [record](../evidence/blood26-key-queue/measurements.txt) compares a pristine archive (`stock`) with the [portable](../scripts/stage-blood26-portable.sh) and [Mac receipt](../scripts/stage-blood26-mac-host.sh) stages together (`ws`). Each Window row starts after one verified Tab onto the target. An admission counts a successful post. A poll counts a nonblocking call reusing the same one-event buffer. Focus moves count observed scene focus changes. Each probe checks that its window closed. The [previous run](../evidence/blood26-key-queue/measurements-039187d.txt) predates the shared close check.

| Window sequence | Admissions | Polls | Focus moves | Down actions |
|---|---:|---:|---:|---:|
| Pending scene rebuild, Down, poll again before and after frame | 1 | 3 | 0 | 1 |
| Two Downs, one marked repeat, two key-ups, poll again | 5 | 6 | 0 | 3 |
| Tab to other rectangle, Down, poll again | 2 | 3 | 1 | 0 |
| Down left queued at close | 1 | 0 | 0 | 0 |
| Replacement, stale post rejected, fresh Down | 1 | 3 | 0 | 1 |
| Direct control, identical Down routed twice, then poll | 0 | 1 | 0 | 2 |

The injected `MOD_REPEAT` flag reached the reducer once. Both releases arrived and added zero Down actions. A disposable negative control explicitly routed the just-polled Down again. The pending-frame test failed on the second action.

**Runner batch.** After focus and Tab setup, two Down posts produced two actions in one `Runner.next` turn. An empty turn, a posted blur and a final empty turn added no actions. Across these four turns there were three admissions and one observed window focus loss. The public producer chooses its own clock. Two extra disposable copies changed only the timestamp assigned in `blood_ui_post_event` to 10,000,000 ns. The same test passed 1/1 on each copy and both actions reported that exact value. The original profiles used the native clock.

**PARTIAL** — Physical keyboard input and actual OS repeat cadence remain untested. Both runs used synthetic inputs to native headless Mac windows at 2×. The pending frame is scene work. The [staged receipt check](../patches/blood-v0.0.26-mac-receipts.patch#L128-L136) is [enabled only for onscreen windows](../patches/blood-v0.0.26-mac-receipts.patch#L177-L181). The tests did not exercise a foreground receipt in flight, saturated inbox, interrupted turn, transport retry or any other host. The result covers ordered delivery while a target remains eligible. It promises neither lossless delivery nor replay safety across transports.

[source]: https://github.com/anomalyco/blood/tree/5e39bf1df33b6f948a10ad29dc8060682bf0233d
[post]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/shell.blood#L235-L239
[producer]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3126-L3137
[appkit]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3599-L3700
[push]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L411-L483
[pop]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L550-L577
[headless]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3185-L3247
[poll]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/core.blood#L1346-L1381
[runner]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L1879-L1899
[tail]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L2076-L2117
[abi]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/gpu/abi.blood#L316-L329
[repeat]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/core.blood#L70-L81
[up]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/core.blood#L790-L811
