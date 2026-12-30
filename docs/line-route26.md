# Immutable text in a confirmed offscreen frame

**Partial evidence for [#250](https://github.com/pyro-swift/vein-ui/issues/250).** A host can read the exact stops of one selected line after a deferred headless Metal frame is confirmed. The [unmodified control](line-stops26.md) still returns zero displayed stops. The [trial](../patches/blood-v0.0.26-line-route.patch) is opt-in, confined to disposable Blood 0.0.26 archives. Keep [Kit #192](https://github.com/pyro-swift/vein-ui-kit/issues/192) blocked and keep whole-record selection.

## Replay

From the Vein root, use a [verified pin](toolchains.md#quickstart).

```sh
shasum -a 256 -c evidence/blood26-line-route/inputs.sha256
scripts/line-stops26.sh "$pin" --portable
scripts/line-stops26.sh "$pin"
scripts/line-route26.sh "$pin" --portable
scripts/line-route26.sh "$pin"
```

The [gate](../scripts/line-route26.sh) compares the same independent consumer in two archives, each with the trial applied. The hostless run starts from stock and the portable stage. The Mac run starts from stock and the portable stage with Mac receipts. The [stage](../scripts/stage-blood26-line-route.sh) checks every touched file against the matching preimage and postimage. The gate reverses the trial and verifies every preimage again. No installed Blood source or normal Vein stage changes.

## Where the positions come from

1. [View.paint_line](../patches/blood-v0.0.26-line-route.patch#L274-L292) measures and paints the original string on its group. It replaces the requested width with the single-line advance. A nonzero revision opts in only on a [matching native width](../patches/blood-v0.0.26-line-route.patch#L501-L559). The [existing width cache][width] otherwise allows fallback on absent, refused or over-budget measurements. Its byte limits, retries, transfer and [font epoch][epoch] remain in use.
2. The [host fixture](../fixtures/blood26-line-route/mac_tests.blood#L9-L18) defers encoding and disables auto-confirmation. It names one visible input owner when submitting the prepared stamp. [The adapter](../patches/blood-v0.0.26-line-route.patch#L364-L451) joins the owner's mark to the encoded run by its byte range, checks the actual frame bytes, and enumerates logical UTF-8 boundaries with the same [grapheme primitive][grapheme] as a field. There is no editable field or new focus owner.
3. A separate call to [field_offsets][offset] would build another Core Text line. [host_field_offsets][fallback] can also fall back to portable estimates. The trial factors out the native offset loop and passes it the actual `draw_line` used by [glyph emission](../patches/blood-v0.0.26-line-route.patch#L157-L201). Only the requested run takes the [cached Core Text label path][label] in place of the [optional fast path][emit]. The adapter refuses truncation and mismatched advances. [Offscreen GPU completion][complete] and an exact [displayed acknowledgement][latch] are separate requirements.
4. The [private result](../patches/blood-v0.0.26-line-route.patch#L452-L493) moves with [FrameData][swap] and follows the [frozen pointer snapshot][freeze]. [Window.displayed_line](../patches/blood-v0.0.26-line-route.patch#L319-L357) checks the current admitted pick, revision, bytes, live draft, host, font epoch, viewport and scale. A newer preparation revokes earlier geometry even after a drop. A returned snapshot conveys no authority for a later action.
5. A copied Window can retain an old frame number. Before returning `Ready`, the query [borrows the live shell](../patches/blood-v0.0.26-line-route.patch#L226-L229) and [checks Metal](../patches/blood-v0.0.26-line-route.patch#L81-L117) on the opening thread. The requested frame must match the [native render sequence][sequence] and still have a fresh offscreen texture. This catches raw submissions and [size or scale changes][resize] even after the original dimensions return. [Font cache invalidation](../patches/blood-v0.0.26-line-route.patch#L69-L76) and [host adoption](../patches/blood-v0.0.26-line-route.patch#L244-L251) revoke the native token. The [shared desktop stub](../patches/blood-v0.0.26-line-route.patch#L29-L43) returns zero for this query on non-Apple builds.

The point parameter uses **window coordinates**. Add [InputEvent.rect][event]'s origin to its local position once. The query checks the live pick and clip, then subtracts run origin and shift once. Nearest visual distance wins, with the later logical byte on a tie. A missing hit never proposes a guessed byte. Keep range identity, revision, endpoint validation via [doc.boundary][doc] and copy policy with the consumer.

## Results and limits

The trial passed 13/13 checks and 61/61 pinned regressions on each Mac profile. Both hostless profiles passed 2/2 denial checks on the same Mac.

The [Mac consumer](../fixtures/blood26-line-route/mac_tests.blood#L20-L59) checks each byte and visual x against literal boundaries and a separate native `WindowHost.field_offsets` call. It checks the advance against `Window.measure_text` and requires nonuniform offscreen pixels for the first line. The two native paths share the platform caret algorithm. This checks association and propagation, without independently certifying Core Text's bidi policy or physical glyph raster positions.

| Input at 16 pt mono, 1× | Bytes | Stops | Advance in points |
|---|---:|---:|---:|
| `A é 中 👩‍💻 Z` | 23 | 10 | 108.10986 |
| `Latin אבג 123 end` | 20 | 18 | 167.27344 |
| Spaces, TAB and ESC | 10 | 11 | 87.34375 |
| Repeated `i` | 4,096 | 4,097 | 40,512 |

[Recorded results](../evidence/blood26-line-route/measurements.txt) cover an equal-x tie, nonmonotonic mixed direction, a 2× resize and shift, two identical siblings, same-slot font rebind, replacement during a pointer callback, dropped and incorrect receipts, remount, and another scene using the same host.

The [original overlay failed four updated tests](../evidence/blood26-line-route/measurements.txt#L29-L41). The consumer now requires refusal through [a cloned Window and a raw submission](../fixtures/blood26-line-route/mac_tests.blood#L264-L293), after [font and feature changes](../fixtures/blood26-line-route/mac_tests.blood#L191-L215), after [size and scale round trips](../fixtures/blood26-line-route/mac_tests.blood#L362-L387) and after [host adoption](../fixtures/blood26-line-route/mac_tests.blood#L389-L411). [Hostless checks](../fixtures/blood26-line-route/line_tests.blood) exercise denial. A [compile-negative check](../fixtures/blood26-line-route/unconfirmed.blood.txt) guards against reading the submitted result directly.

- Each submission allows one input owner and one unambiguous painted run. The 50 KiB limit applies only to [`LineRequest`](../patches/blood-v0.0.26-line-route.patch#L51-L60), 49,224 bytes on this arm64 build. Each retained result, frozen snapshot or caller-owned copy holds at most 4,096 text bytes and 4,097 stops. The Mac bridge uses the existing opaque host handle. No pointer enters View declarations or returned geometry. No second shape cache is retained. The trial adds per-mark and measurement metadata and copies snapshots. Peak memory, allocation cost and input latency remain unqualified.
- The [offset routine](../patches/blood-v0.0.26-line-route.patch#L176-L190) also uses [fixed local arrays][locals] and temporary heap storage. The 4,096-character ASCII case needs a [16,384-byte caret table and 512-byte bitset][caret]. For mixed lines with more than 32 Core Text runs, [two additional arrays][runs] cost 56 bytes per run on this build. These counts exclude allocator overhead, strings, Core Text objects including any [direction probe][direction], Blood vectors and the renderer's own storage.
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
[sequence]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L6764-L6773
[resize]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L6101-L6119
[locals]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L1574-L1597
[caret]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L1736-L1760
[runs]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L1623-L1632
[direction]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L1488-L1508
