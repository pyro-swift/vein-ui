# Immutable text in a confirmed offscreen frame

**Partial evidence for [#250](https://github.com/pyro-swift/vein-ui/issues/250).** A host can read the exact stops of one selected line after a deferred headless Metal frame is confirmed. The [unmodified control](line-stops26.md) still returns zero displayed stops. The [trial](../patches/blood-v0.0.26-line-route.patch) is opt-in, confined to disposable Blood 0.0.26 archives. Keep [Kit #192](https://github.com/pyro-swift/vein-ui-kit/issues/192) blocked and keep whole-record selection.

## Replay

From the Vein root, use a [verified pin](toolchains.md#quickstart).

```sh
shasum -a 256 -c evidence/blood26-line-route/inputs.sha256
scripts/line-stops26.sh "$pin"
scripts/line-route26.sh "$pin" --portable
scripts/line-route26.sh "$pin"
```

The [gate](../scripts/line-route26.sh) compares the same independent consumer in two archives, each with the trial applied. The hostless run starts from stock and the portable stage. The Mac run starts from stock and the portable stage with Mac receipts. The [stage](../scripts/stage-blood26-line-route.sh) checks every touched file against the matching preimage and postimage. The gate reverses the trial and verifies every preimage again. No installed Blood source or normal Vein stage changes.

## Where the positions come from

1. [View.paint_line](../patches/blood-v0.0.26-line-route.patch#L209-L229) measures and paints the original string on its group. It replaces the requested width with the single-line advance. A nonzero revision opts in only on a [matching native width](../patches/blood-v0.0.26-line-route.patch#L434-L493). The [existing width cache][width] otherwise allows fallback on absent, refused or over-budget measurements. Its byte limits, retries, transfer and [font epoch][epoch] remain in use.
2. The [host fixture](../fixtures/blood26-line-route/mac_tests.blood#L9-L18) defers encoding and disables auto-confirmation. It names one visible input owner when submitting the prepared stamp. [The adapter](../patches/blood-v0.0.26-line-route.patch#L303-L386) joins the owner's mark to the encoded run by its byte range, checks the actual frame bytes, and enumerates logical UTF-8 boundaries with the same [grapheme primitive][grapheme] as a field. There is no editable field or new focus owner.
3. A separate call to [field_offsets][offset] would build another Core Text line. [host_field_offsets][fallback] can also fall back to portable estimates. The trial factors out the native offset loop and passes it the actual `draw_line` used by [glyph emission](../patches/blood-v0.0.26-line-route.patch#L110-L155). Only the requested run takes the [cached Core Text label path][label] in place of the [optional fast path][emit]. The adapter refuses truncation and mismatched advances. [Offscreen GPU completion][complete] and an exact [displayed acknowledgement][latch] are separate requirements.
4. The [private result](../patches/blood-v0.0.26-line-route.patch#L390-L430) moves with [FrameData][swap] and follows the [frozen pointer snapshot][freeze]. [Window.displayed_line](../patches/blood-v0.0.26-line-route.patch#L256-L291) checks the current admitted pick, revision, bytes, live draft, host, font epoch, viewport and scale. A newer preparation revokes earlier geometry even after a drop. An ordinary flush also invalidates the host token. A returned snapshot conveys no authority for a later action.

The point parameter uses **window coordinates**. Add [InputEvent.rect][event]'s origin to its local position once. The query checks the live pick and clip, then subtracts run origin and shift once. Nearest visual distance wins, with the later logical byte on a tie. A missing hit never proposes a guessed byte. Keep range identity, revision, endpoint validation via [doc.boundary][doc] and copy policy with the consumer.

## Results and limits

The [Mac consumer](../fixtures/blood26-line-route/mac_tests.blood#L20-L61) checks each byte and visual x against literal boundaries and a separate native `WindowHost.field_offsets` call. It checks the advance against `Window.measure_text` and requires nonuniform offscreen pixels for the first line. The two native paths share the platform caret algorithm. This checks association and propagation, without independently certifying Core Text's bidi policy or physical glyph raster positions.

| Input at 16 pt mono, 1× | Bytes | Stops | Advance in points |
|---|---:|---:|---:|
| `A é 中 👩‍💻 Z` | 23 | 10 | 108.10986 |
| `Latin אבג 123 end` | 20 | 18 | 167.27344 |
| Spaces, TAB and ESC | 10 | 11 | 87.34375 |
| Repeated `i` | 4,096 | 4,097 | 40,512 |

[Recorded results](../evidence/blood26-line-route/measurements.txt) cover an equal-x tie, nonmonotonic mixed direction, a 2× resize and shift, two identical siblings, same-slot font rebind, replacement during a pointer callback, dropped and incorrect receipts, remount, and another scene using the same host. [Hostless checks](../fixtures/blood26-line-route/line_tests.blood) exercise denial. A [compile-negative check](../fixtures/blood26-line-route/unconfirmed.blood.txt) guards against reading the submitted result directly.

- Each submission allows one input owner and one unambiguous painted run. [Native scratch](../patches/blood-v0.0.26-line-route.patch#L23-L71) is bounded to 50 KiB per active request on the opening thread. Each retained result, frozen snapshot or caller-owned copy holds at most 4,096 text bytes and 4,097 stops. The Mac bridge uses the existing opaque host handle. No pointer enters View declarations or returned geometry. No second shape cache is retained. The trial adds per-mark and measurement metadata and copies snapshots. Allocation cost and input latency remain unqualified.
- Only left-aligned, unscaled, full single lines with ordinary rectangular clips and representable 1/64 pt sizes are in scope. Empty strings, CR/LF, multiple marks, unsupported tracking, tabular overrides, slot feature overrides and unbound user slots yield `Unavailable`. No character highlighting is claimed. An interval between two bidi carets can enclose unrelated glyphs.
- This gate uses synthetic input, synchronous headless Metal and explicit logical confirmations on macOS arm64. It provides no onscreen, physical input, Windows, Linux or Web result. The Mac receipt stage is present in the staged archive. No drawable receipt is inferred from readback.

## Next decision

Keep the experiment isolated. Before a normal Runner can use it, carry the result through an actual asynchronous accepted receipt and deliver the validated revision and hit through the existing [input event][event]. The current host query borrows Window and Scene, which a pure Kit reducer does not own. Require the same denial checks for frozen batches and delayed events on that path. Remove the overlay when an unmodified Blood consumer can pass the equivalent checks, including a positive replacement for the stock failure control, without a host handle in application code.

[width]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/text/measure_cache.blood#L309-L340
[epoch]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/text/measure_cache.blood#L265-L288
[grapheme]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/field/layout.blood#L28-L53
[offset]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L1558-L1573
[fallback]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/field/offsets.blood#L191-L210
[label]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L3886-L3951
[emit]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L4463-L4497
[complete]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L7473-L7497
[latch]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/authority/contract.blood#L113-L171
[swap]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/routing/routes.blood#L616-L643
[freeze]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/routing/routes.blood#L266-L282
[event]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/view.blood#L1766-L1777
[doc]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/doc/contract.blood#L101-L112
