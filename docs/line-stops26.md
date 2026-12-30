# Immutable line stops on Blood 0.0.26

**Keep [#250](https://github.com/pyro-swift/vein-ui/issues/250) open.** The Mac host can measure grapheme positions immediately. A later pointer press on the painted group has no access to those positions through its displayed route. Keep whole-record selection in the consumer. Character endpoints and partial highlighting remain unqualified. No production change or third-party request accompanies this probe.

## Replay

Use an [official pin](toolchains.md#quickstart) from the Vein root. The [gate](../scripts/line-stops26.sh) builds the same package twice with separate databases. The full run uses stock and the portable plus Mac receipt stages. The hostless run uses stock and the portable stage alone.

```sh
shasum -a 256 -c evidence/blood26-line-stops/inputs.sha256
scripts/line-stops26.sh "$pin" --portable
scripts/line-stops26.sh "$pin"
```

Both profiles passed 3/3 hostless checks and 8/8 full diagnostics on macOS arm64. A pass reproduces the limitation. To repeat the [failing assertion](../evidence/blood26-line-stops/measurements.txt), change only [the count check](../fixtures/blood26-line-stops/mac_tests.blood#L74) in a disposable copy to `assert routes.stops.len() == count`. Both profiles failed on the first line. The gate prints its evidence directory with the per-profile logs and compared traces.

## What survives the frame

The [consumer](../fixtures/blood26-line-stops/line_tests.blood) paints one line with the width returned by `View.measure_text`. The [Mac check](../fixtures/blood26-line-stops/mac_tests.blood) retains each UTF-8 byte offset and native x as a `GlyphStop`. It checks exact agreement with the host helper and looks up positions by byte for the bidi and equal-x cases. It verifies the submitted run's bytes, size, face and width, reads back nonuniform Metal pixels and sends a synthetic press and release. Each press reached the same control and frame once.

| Input at 16 pt, system mono, 1× | Bytes | Native stops | Advance and stop span (pt) | Displayed stops |
|---|---:|---:|---:|---:|
| `A é 中 👩‍💻 Z` | 23 | 10 | 108.10986 | 0 |
| `Latin אבג 123 end` | 20 | 18 | 167.27344 | 0 |
| `" A\tB \x1b Z  "` | 10 | 11 | 87.34375 | 0 |

[PaintText][paint] leaves picking with its enclosing group. [InputEvent][event] supplies group-local coordinates. After shrinking a 2× surface from 320 to 80 pt and shifting the run by −12 pt, the next frame retained the owner and delivered x = 20 pt for a press at 20 pt. [Routing][routes] records the group's rectangle. Only field actions reach [stop publication][fields], which skips read-only fields.

**PARTIAL.** [Automatic confirmation][publish] publishes logical routes on encoding. Offscreen readback checks that the frame contains ink. The [native offset query][native] builds its own Core Text line and masks packed features to the face slot. Width agreement cannot establish shared shaping with [the painted run][render], per-glyph pixel positions, physical input, onscreen receipts or scanout. Windows, Linux and Web remain unqualified.

## Why a local adapter is unsafe

- **Guessed offsets.** The [width cache][cache] stores a scalar and [substitutes a fallback][fallback] on invalid replies. At the 4,096-byte limit both measurements gave 40,512 pt. At 4,097 bytes the View reported 39,331.203 pt and the host 40,521.89 pt. [The offset helper][helper] can also substitute portable results. With no host it returned zero stops while [field layout][shape] still supplied x = 8.8 pt for `A`.
- **Stale fonts.** Rebinding the same user slot from Menlo to Helvetica changed the advance and final native stop for `iiii` to 14.21875 pt. Repeating `TextField.layout` returned the old 38.53125 pt at byte 4. [Window.font][font] increments the [measurement epoch input][epoch]. The [field reuse check][shape] compares the host and font parameters without that revision.
- **Different editing semantics.** [TextField.set][normalize] reduced the ten-byte line to nine bytes. When the probe bypassed normalization, all eleven read-only field stops matched the native byte offsets and x coordinates exactly. A drag produced zero changes and no selection. Blood [skips read-only hits][hit] and [suppresses changes][change]. [View.editor_in][editor] requires a shared document and pane. As a positive control, the editable field accepted a stamped selection, rejected it after a dropped equal-length replacement, then accepted the same endpoints with the live revision.
- **Ambiguous coordinates.** At byte 8 of the mixed line, prefix width was 68.94531 pt and full-line x was 118.109375 pt. The interval between bytes 6 and 8 encloses byte 14's x. In the control line, bytes 5 and 6 share x = 47.78125 pt and the field hit chooses byte 6. Sorting or collapsing stops loses information.

## Smallest upstream change to test

Expose optional immutable geometry for a visible or selected run on the existing [View measurement path][view]. Preserve the current [cache bounds][limits] and bound total stops as well. Return pending or unavailable on a miss, refusal, unsupported font profile, absent host or exhausted budget. Ready requires the original bytes, resolved font and features, scale and host/font epoch, advance and all logical byte/x pairs from the shaped run. Keep the host handle private.

Publish the result with its owner generation, revision, stamp, clip and shift through the existing [displayed latch][latch] and [frozen pointer snapshot][fields]. Check current admission on each use. A prepared, dropped, foreign or superseded frame must never supply new geometry. Test the same-slot change, resize, scale, scrolling, remount and delayed press again. Require deterministic ties, and return unsupported for a character highlight unless the host proves its visual fragments.

Retire the expected absence check only when the same independent consumer can compare every returned stop after input against the native reference, reject the stale and fallback controls, and pass on stock without a Vein overlay. Kit retains record identity, byte validation, the single scroll mapping and range policy.

[paint]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/paint_text.blood#L48-L97
[event]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/view.blood#L1766-L1777
[routes]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/routing/routes.blood#L363-L379
[fields]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/routing/routes.blood#L266-L311
[publish]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/routing/routes.blood#L662-L669
[native]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L1546-L1573
[render]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L4463-L4478
[cache]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/text/measure_cache.blood#L48-L86
[fallback]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/text/measure_cache.blood#L375-L425
[helper]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/field/offsets.blood#L191-L210
[shape]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/field/layout.blood#L28-L73
[font]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/shell.blood#L819-L840
[epoch]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/text/measure_cache.blood#L265-L288
[normalize]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/field/field.blood#L73-L104
[hit]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/slab/field.blood#L1023-L1055
[change]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/view.blood#L2750-L2762
[editor]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/editor.blood#L91-L110
[view]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/view.blood#L347-L394
[limits]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/text/measure_cache.blood#L6-L18
[latch]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/authority/contract.blood#L113-L171
