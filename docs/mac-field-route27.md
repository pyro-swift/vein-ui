# Mac text delivery during redraw on Blood 0.0.27

**Keep [#287](https://github.com/pyro-swift/vein-ui/issues/287) open.** Both ordinary and outline E01 lost an accepted character during a 1 Hz refresh. The existing receipt check also prevented a stale edit to a different draft. The [qualified profiles](blood27.md) and Kit lock remain unchanged. The [0.0.26 reproduction](mac-field-route26.md) remains available.

## Ordered delivery experiment

In [the synchronized replay at `59831c4`](../evidence/blood27-mac-field-route/59831c4/README.md), each experimental build delivered the second `r` once after the matching refresh displayed. Both reached eight edits and focused AXValue `Worker 0`. The [earlier control](../evidence/blood27-mac-field-route/6d705c2/README.md) ended with `Worke 0` on both paths.

Only Search jobs in the disposable E01 build opted in. Its [binding generation](../fixtures/blood27-mac-field-route/search-binding.patch) survives refresh and local edits and changes on Clear or an external filter. Blood keeps the complete payload in its FIFO. [Ordered routing](../fixtures/blood27-mac-field-route/ordered.md) checks the displayed editing state again before dispatch.

The [headless tests and limits](../evidence/blood27-mac-field-route/59831c4/README.md#headless-regressions) cover the earlier stale edit after a focus round trip, interrupted composition and late presentation. A zero generation keeps strict receipt admission and cancellation on unmark. Explicit replacement ranges on nonempty insertions affect unbound fields too. The candidate still needs compatibility review and production qualification.

## What failed on a live Mac

In the [serial replay](../evidence/blood27-mac-field-route/README.md), the producer checked the child's focused Search jobs AXTextField before every character of `Worker 0`. It sent the second `r` after observing a refresh and a new submission. Both traces recorded seven one-byte inserts, seven matching Runner decisions, seven FIFO reads and six routed named keys including five setup Tabs and Space.

| E01 profile | Refresh submission armed (ns) | Second r accepted (ns) | Presentation (ns) | Edits | Query and independent AXValue |
|---|---:|---:|---:|---:|---|
| [Ordinary](../evidence/blood27-mac-field-route/overlap.txt#L71-L91) | 1981322026680291 | 1981322030222916 | 1981322050778875 | 7 | `Worke 0` |
| [Outline](../evidence/blood27-mac-field-route/overlap.txt#L166-L186) | 1981326963229375 | 1981326964350500 | 1981326988257500 | 7 | `Worke 0` |

The timestamp from the text client matches the refused commit. Window identity and focus were present, a receipt was pending and presentation time was zero. Runner drained that `r`. There was no edit before the following Space. The [callback prefix flags](../fixtures/blood27-mac-field-route/prefix.patch) show that Space extended `Worke` directly. The final zero completed `Worke 0` before AX readback.

## Why a local admission change is unsafe

1. On stock [insertText:replacementRange:][client], Blood pairs the complete UTF-8 bytes with a header by FIFO order. The header has time, flags, length and first scalar. It lacks the originating edit transaction. Blood discards the replacement range. [Marked text][marked] has one mutable snapshot and self-contained clears. [Decoding][decode] drains a commit or reads the current marked text.
2. [Stock Runner][runner] checks window lifetime, then routes into the current Scene. [Scene.field_route][route] verifies focus and admitted displayed ownership. [Field edits][commit] use the current field and selection. [View.field][field] retains editor state by key, resets it for changed bytes and invokes the callback supplied by the current draw. Equal bytes can keep the same text revision across a changed binding.
3. The [Mac receipt stage][receipt] clears the presentation timestamp when submitting and holds the frame until settlement. The [refusal path][deny] drains the paired bytes. Waiting for the receipt alone still leaves an earlier event older than the new presentation.

The [paired binding test][pair] queues a real `r` while the empty search field is focused at byte zero. The next draw changes only status in one trial. In the other, the same key and empty value send replies to a different draft. Both displayed field routes compare equal before and after the redraw, including owner generation and text revision. In the staged trials both selections also remained collapsed at zero.

| Required result | [Stock Runner](../evidence/blood27-mac-field-route/stock.log) | [Both receipt profiles](../evidence/blood27-mac-field-route/staged.log) |
|---|---|---|
| Preserve the original binding's edit | One edit to the original | Lost |
| Reject the event on rebinding | One edit to the replacement | Rejected |

An exception based on the matching route, text revision and selection cannot distinguish those histories. Even a successful test of a changed string would miss the equal-value replacement. Replaying from the first scalar also loses the rest of a composed run. A separate range control requests replacing `o` in `old` with `r` and gets `oldr` on all three profiles.

## Unmark, discard and resumed composition

Apple recommends [accepting active text on unmark](https://developer.apple.com/documentation/appkit/nstextinputclient/unmarktext%28%29) and provides [discardMarkedText](https://developer.apple.com/documentation/appkit/nstextinputcontext/discardmarkedtext%28%29) for cancelling a conversion session. [Rune’s tests](https://github.com/anomalyco/rune/blob/5db734e2097127b1c88eba0c9dcf24111fd91edc/crates/rune-window/src/macos/ime_tests.rs#L357-L385) distinguish these operations. Its [intermediate commit case](https://github.com/anomalyco/rune/blob/5db734e2097127b1c88eba0c9dcf24111fd91edc/crates/rune-window/src/macos/ime_tests.rs#L598-L617) also checks that a commit precedes resumed marked text. These are reference behaviors for the existing Blood editor.

In the [client controls](../fixtures/blood27-mac-field-route/edit_tests.blood#L193-L233), Blood [unmarkText][unmark] clears the active candidate without committing it, even with no pending receipt. A separate cancellation sequence explicitly sets marked text to empty and supplies no insertion. During a pending status frame both operations clear the native snapshot yet leave the Scene marked after settlement. The fresh `!` clears it. The headless test does not call the system [input context discard path][discard].

## Required upstream guarantee

Blood needs a way to prove that the original editing transaction is still current when dispatching buffered input.

- Bind a native edit to the displayed host and field lifetime and an explicit binding generation. Revoke it even for equal-value replacement or changing the recipient. Preserve the original text revision, directional selection and composition context. Only preceding accepted edits in that transaction may advance the basis.
- Retain the ordered complete payload, replacement range, preedit, clear and commit through receipt settlement and interrupted turns. Match the actual submission and current eligibility before delivery. A successful edit must reach exactly one field once.
- Invalidate the transaction on focus transfer, blur, disabled editing, retirement, hidden or closed windows, resize, failed submission, drop, timeout or device/layer change. Resolve cancellation and paired bytes once. The following fresh event must see its own payload.

The [native tests](../fixtures/blood27-mac-field-route/) exercise a subset of those boundaries. Requalify the receipt and input gates, both forced live overlaps and all controls before shipping a correction. No additional Kit editor, queue or timing workaround is required for the diagnostic.

[client]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/mac/shell_mac.m#L1760-L1848
[marked]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/mac/shell_mac.m#L1860-L1938
[decode]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/window/core.blood#L663-L701
[runner]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/app/runner.blood#L1879-L1962
[route]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/routing/routes.blood#L847-L863
[commit]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/slab/field.blood#L979-L1005
[field]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/view.blood#L2769-L2849
[receipt]: ../patches/blood-v0.0.26-mac-receipts.patch#L82-L159
[deny]: ../patches/blood-v0.0.26-mac-receipts.patch#L286-L302
[pair]: ../fixtures/blood27-mac-field-route/edit_tests.blood#L158-L191
[unmark]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/mac/shell_mac.m#L1919-L1938
[discard]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/mac/shell_mac.m#L5018-L5040
