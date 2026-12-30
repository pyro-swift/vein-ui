# Text commits during a Mac display update · #285

**Keep the receipt check and one Blood editor.** In three [live E01 development trials][live], AppKit delivered a commit and the staged Runner refused it at `mac_can_route`. A display update was pending. The editor never received that commit. A [windowless control][fixture] reproduced the loss by changing only when an unrelated update was confirmed.

## Where the live trials diverged

[Kit E01][exam] registers a [one-second refresh][timer]. An external process sent five Tabs, then a PID-targeted down/up pair with explicit Unicode for each character of `Worker 0`. In the [original report][issue], one 320 ms pass read `Wrkr 0`. The [paired release trials][qa] checked Search jobs focus before each character, varied the initial delay and waited an extra 750 ms. Eleven reads matched and one outline trial returned `Worke 0`. These binaries had no internal trace. The first failing stage in those runs remains unknown.

The [follow-up][replay] used the same producer with fresh `--dev` children and logging in disposable workspaces. Both profiles started from the [same six Mac receipt files][stage]. Each of the 12 children recorded 13 key downs, seven accepted one-byte inserts and six routed named keys (Tabs and Space). The seven commit timestamps matched Runner decisions in order. The FIFO returned seven one-byte payloads. Nine trials produced eight edits and the full query in both model and AX.

| Development trial | Wait / initial delay (ms) | Refused commit position | Edits | Focused AXValue |
|---|---:|---|---:|---|
| [Outline][first] | 320 / 0 | First | 7 | `orker 0` |
| [Outline][second] | 120 / 0 | Sixth, second `r` | 7 | `Worke 0` |
| [Ordinary][fourth] | 320 / 0 | Fourth | 7 | `Worer 0` |

In each miss a refresh preceded submission. The commit's timestamp matched a refusal with focus and identity present, a pending receipt and presentation time zero. Runner consumed the paired payload without an edit. The next confirmed presentation was later than the commit. With [145 ms initial delay][admit], the same second `r` reached the model after confirmation.

The [trace][trace] identified `r` at insertion and FIFO pop and tested the model against `Worker 0` and `Worke 0`. For the other two misses it proved a seven-byte, incomplete model. The missing `W` and `k` are inferred from event order and the AX read. Stale AX alone cannot explain these short models. The trace did not measure the exact AX publication time or identify a unique cause for every lost character. The small sample and instrumentation preclude a comparison of loss rates.

## Windowless control

[The earlier Down experiment][down] demonstrated rejection during an outstanding submission with both AppKit and native inbox producers. Its probe excluded fields and composition. It established neither which text event was produced here nor what happened to its payload.

| Windowless probe | Admission of the second `r` | Edit callbacks | Final model |
|---|---|---:|---|
| Status update confirmed before event time | Accepted | 8 | `Worker 0` |
| Same update pending at admission | Refused | 7 | `Worke 0` |

The [fixture][fixture] submits real Scene revisions with automatic confirmation off. It sets synthetic receipt identity and times on a hostless slot and calls the staged predicate for each event. It supplies seven one-byte commits and a named Space, then passes only admitted inputs to `Scene.input_with` and counts `View.field` replies. Confirming the pending revision later leaves the original event older than presentation. Fresh Space and zero both reach the field. The predicate also rejects a scalar `EV_TEXT` and a preedit at the same pending time. Those two checks cover admission alone.

**PARTIAL** — [Both tests passed][results] on macOS 26.5.2 arm64 with Blood 0.0.26. This isolates a sufficient loss mechanism. The fixture bypasses AppKit, native FIFO, Runner polling and receipt drain, actual Metal timing, the live subscription, Kit and AX. It makes no physical typing or screen reader claim.

## From key to query

1. **Producer and text client.** Stock Blood [checks the active IME cursor and marked text][eligible] before [interpreting a key][key]. The IME can handle a key without calling `insertText:`. A printable fallback can become `EV_TEXT`. Outside composition [Space is named][space]. [Key-up][key] is separate.
2. **Two queues.** [`insertText:`][insert] encodes UTF-8, timestamps the callback and pairs committed bytes with an `EV_COMMIT` inbox entry. It rolls the bytes back if insertion fails. [Polling][poll] drains event headers. [`Window.event_input`][decode] reads the [current preedit snapshot or next commit][read] via the [native adapter][native]. A successful [FIFO read][pop] consumes that payload. [Posting just a header][post] cannot emulate this pair.
3. **Earliest demonstrated mismatch.** [Stock Runner][cursor] advances the batch cursor, checks the window sequence and [starts routing][route]. The [Mac stage][enable] additionally [clears presentation time on submission][gate]. A non-lifecycle input needs a focused window, valid identity, no pending receipt and an event time at least the accepted presentation time. On [refusal][refuse] Runner still calls `event_input` for preedit or commit and discards the result before dispatch. Leaving the bytes in the FIFO would mispair the next commit.
4. **Reduction and readback.** Admitted [commits][dispatch] reach the [focused editable field][field]. [`View.field`][view] emits a changed value. The [Kit adapter][adapter] wraps it in `.Edited`. Outside pending review, the [exam reducer][reducer] sends it to [`exam_set_query`][update], which [copies the whole query][setter]. [Sampling][sample] updates the model without appending characters. [Mac AX publication][publish] waits for the confirmed frame. [`accessibilityValue`][ax] reads published text. A delayed AX read alone cannot locate a missing callback or prove a current model value.

## What a safe change needs

The [negative control][replacement] kept the same focused target while replacing `old` with `new`. Passing a delayed `r` directly to the Scene then produced `newr` once. A check of field key and generation alone would let an old edit alter replacement text.

Investigate ordered admission in Blood `pkg/ui`. Before enabling a change, correlate receipt identity, each complete fixture payload, the `.Edited` callback, query revision and AX publication in an owned replay. Require these tests.

- Preserve each event's order and original accepted authority. Keep its complete payload and composition state paired through settlement, interrupted turns and bursts. Deliver each eligible commit once, including repeats and multi-scalar text. Never reconstruct text from the first scalar.
- Require the matching displayed receipt and continuity of the editing owner, binding, draft revision, selection and eligibility. Account for preceding accepted edits. Cancel on external replacement, remount or generation change, focus transfer, blur, hide, close, resize, lost device or layer, dropped receipt or timeout.
- Keep marked text, clear and composed commit ordered. Cancellation must clear preedit and retire pending bytes exactly once without a later edit or a transfer to another field. Preserve Blood as the only input owner. Avoid Kit buffering, reposts and global input.

Run the [windowless gate](../scripts/mac-field-route26.sh) from the repository root with the [verified pin](toolchains.md#quickstart). It applies the existing portable and receipt stages in a disposable workspace.

```sh
scripts/mac-field-route26.sh "$pin"
scripts/check-invariants.sh
```

[fixture]: ../fixtures/blood26-mac-receipts/field_route_tests.blood#L44-L111
[replacement]: ../fixtures/blood26-mac-receipts/field_route_tests.blood#L113-L131
[results]: ../evidence/blood26-mac-field-route/measurements.txt#L1-L20
[qa]: ../evidence/blood26-mac-field-route/measurements.txt#L22-L45
[replay]: ../evidence/blood26-mac-field-route/README.md
[live]: ../evidence/blood26-mac-field-route/live.txt#L1-L28
[first]: ../evidence/blood26-mac-field-route/live.txt#L30-L43
[second]: ../evidence/blood26-mac-field-route/live.txt#L45-L64
[fourth]: ../evidence/blood26-mac-field-route/live.txt#L66-L79
[admit]: ../evidence/blood26-mac-field-route/live.txt#L81-L87
[trace]: ../evidence/blood26-mac-field-route/trace.patch
[stage]: ../patches/blood-v0.0.26-mac-receipts.after.sha256
[down]: mac-navigation26.md
[issue]: https://github.com/pyro-swift/vein-ui/issues/285
[exam]: https://github.com/pyro-swift/vein-ui-kit/blob/988963fca5bcb37c344c8054b242c60fccb51373/examples/window-process-exam/main.blood#L3-L17
[timer]: https://github.com/pyro-swift/vein-ui-kit/blob/988963fca5bcb37c344c8054b242c60fccb51373/packages/vein-ui-kit/native/window.blood.in#L67-L84
[adapter]: https://github.com/pyro-swift/vein-ui-kit/blob/988963fca5bcb37c344c8054b242c60fccb51373/packages/vein-ui-kit/window_adapter.blood#L61-L71
[reducer]: https://github.com/pyro-swift/vein-ui-kit/blob/988963fca5bcb37c344c8054b242c60fccb51373/examples/window-task-monitor/exam.blood#L265-L273
[update]: https://github.com/pyro-swift/vein-ui-kit/blob/988963fca5bcb37c344c8054b242c60fccb51373/examples/window-task-monitor/exam.blood#L164-L170
[setter]: https://github.com/pyro-swift/vein-ui-kit/blob/988963fca5bcb37c344c8054b242c60fccb51373/packages/vein-ui-kit/table_model.blood#L73
[sample]: https://github.com/pyro-swift/vein-ui-kit/blob/988963fca5bcb37c344c8054b242c60fccb51373/examples/window-task-monitor/exam.blood#L228-L240
[eligible]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3091-L3096
[space]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3031-L3043
[key]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3596-L3701
[insert]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L1724-L1812
[poll]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3721-L3729
[post]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3126-L3137
[decode]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/core.blood#L640-L702
[read]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/field/host.blood#L31-L81
[native]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L4893-L4911
[pop]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/ui_ime.h#L259-L274
[cursor]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L1879-L1899
[route]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L1949-L1962
[enable]: ../patches/blood-v0.0.26-mac-receipts.patch#L177-L181
[gate]: ../patches/blood-v0.0.26-mac-receipts.patch#L128-L161
[refuse]: ../patches/blood-v0.0.26-mac-receipts.patch#L286-L302
[dispatch]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/step.blood#L4962-L4980
[field]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/slab/field.blood#L924-L949
[view]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/view.blood#L2837-L2845
[publish]: ../patches/blood-v0.0.26-mac-receipts.patch#L101-L126
[ax]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/a11y_mac.m#L167-L185
