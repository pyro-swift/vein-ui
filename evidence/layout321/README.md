# Local width replay (#321 under #319)

**Reuse** Blood View for fixed tracks and weighted rows. **Retain** the
local reflow requirement in #301 under #300. In the plain row control at
331.75 pt the fourth box remains at x=252, y=0 and its right edge exceeds
the row by 0.25 pt. Rune and Taffy with wrap enabled put it at x=0,
y=24. With wrap disabled all three agree. The local width was correct in
both versions. The missing behavior is line formation and its reserved
height. This comparison does not qualify a new solver, a consumer resize
loop, the legacy Vein patches or the anchored content work in #302.

## Mapping and acceptance rules

- Every program creates an 800 pt outer parent, a definite unpadded column
  and a full-width row (Fill or 100%). Row border-box width equals the
  requested content width plus any padding. No border or margin except in
  the extra-gap control. Padding is either zero or 7 left and 11 right.
  Rectangles are 80 by 20 pt, minimum width 80, no shrink and no fonts.
  Both gaps are 4 pt. The flex control uses two 164 by 20 pt bases,
  minimum 80, grow and shrink weights 1 each.
- Geometry is in logical points with top-left origin. Compare each x, y,
  width and height within 0.001 pt, exact line membership and exact
  normalized device edges. Snap absolute near and far edges separately
  at 2×, nearest pixel with positive ties down. These are calculated
  comparison edges, not framebuffer samples. GPUI reports already-snapped
  prepaint bounds at the asserted 2× scale, so its logical pre-snap bounds
  are unavailable. Check its rounding controls separately.
- Fixed tracks always use three 80 pt columns with source-order placement.
  Auto uses Rune auto-fill or Taffy repeat(auto-fill, minmax(80pt, 1fr)).
  No spans, dense placement or intrinsic track sizing. Blood's additional
  three_or_four and inset_tracks cases receive a literal track list for
  each step. They test placement and picking only. Automatic wrap and
  auto-fill remain unsupported here on direct Blood View. GPUI covers
  only the shared Flex subset.
- Each JSON line records case, step, then row and children A through D
  as [x,y,w,h]. All ancestors begin at the origin. The [checker](../../fixtures/layout321/check.py)
  rejects missing, duplicate and non-finite observations and emits line
  indices and snapped [left,top,right,bottom] for every box.

## Results

| Content pt | Wrap lines | Row height pt | D left/top pt | Each flex width pt | GPUI row width pt |
|---|---|---|---|---|---|
| 331.75 | ABC / D | 44 | 0,24 | 163.875 | 331.5 |
| 332 | ABCD | 20 | 252,0 | 164 | 332 |
| 332.25 | ABCD | 20 | 252,0 | 164.125 | 332 |
| 331.75 return | ABC / D | 44 | 0,24 | 163.875 | 331.5 |

[Rune](rune.jsonl) and [Taffy](taffy.jsonl) agree across 24 matched
observations. The padded row moves D right by 7 without changing lines.
Auto-fill also changes line count at 332, but at 331.75 it places B at
111.916664 instead of 84. Extra track space explains that difference.
[GPUI](gpui.jsonl) preserves the Flex line decisions. Its first observable
difference is the row edge at 331.5. At that width A and B in the weighted
row are 163.5 and 164 pt. At exactly 332 the bounds agree. GPUI uses
Taffy internally and is a public integration control, not a second oracle.

[Blood](blood.jsonl) reproduces the nowrap, weighted and fixed grid
controls and the listed wrap geometry with explicitly supplied tracks.
The [Vein fixture](../../fixtures/layout321/layout321_tests.blood) uses
one Scene per case, instant motion and FakeShell. It checks the current
colored D rectangle by Scene.pick at (40,34) or (292,10), plus the left
inset, and rejects the other position. The owner remains
root/wrapper/row/d across both transitions. This tests the direct View
scene. Retained Tree, actual display, focus, click delivery and GPU
completion remain unqualified.

The stale-parent control first diverges at the row width (332 instead
of 331.75). The extra 4 pt trailing margin keeps A–C in place at 332
but demands 336 pt. Row height changes from 20 to 44 and D moves down.
Both must be rejected. An initial Rune adapter trial omitted the dirty
child signal on the outer node and repeated the first width. The replay
marks that node dirty when the wrapper changes.

## Replay

macOS 26.5.2 arm64, rustc 1.100.1, debug Cargo profiles. Use checkout
paths at these revisions. Scripts stage Git archives in temporary directories.

| Input | Revision |
|---|---|
| [Blood](https://github.com/anomalyco/blood) | 5efea40fba346e8f81540ba851b9c5e12fbde042 |
| [Rune](https://github.com/anomalyco/rune) | a9c429fe8c2e4815d49437b196edeb5909c634c6 |
| [GPUI](https://github.com/zed-industries/gpui) | 17109f07a5a7f75b484de73404341b40497c957a |
| Offline Taffy | 0.16.1, [locked dependencies](../../fixtures/layout321/Cargo.lock) |

Blood stage 1 used the official 0.0.30 macOS arm64 seed, not a host pin.
From the Blood checkout stage with `sh tools/stage-bootstrap-ws.sh "$boot"`,
then inside that workspace run `SOURCE_DATE_EPOCH=0 "$seed/blood" build --db "$db" blood.drive.main -o "$bin/blood"`
and `"$bin/blood" build --std-store "$bin/std-store"`.
Observed SHA-256 for blood was `77c3289bdf54ad80005d02c73272d5be16039f1412893b8c95577f49a29335e7`
and for sysroot.k2 was `07fde755f249732634528ec0cc49b93d4dc19f38b8c54cb4377ffdaa6dffeba8`.
The native test uses --show-output. GPUI uses test-support and
gpui_platform/runtime_shaders with a simulated window. Rune uses default
rune-layout features and no external dependencies.

```sh
python3 fixtures/layout321/check.py evidence/layout321
# Provision the isolated Cargo cache once. Taffy itself always runs offline.
cargo fetch --locked --manifest-path fixtures/layout321/Cargo.toml
fixtures/layout321/replay.sh "$blood_source" "$bin" "$rune" "$gpui" "$fresh_output"
```
