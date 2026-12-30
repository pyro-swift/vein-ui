# Projected faces in an ordinary Blood canvas · #255

Use [these three operations](../engine/canvas_faces.blood) inside a Blood canvas callback. Set the local clip once with `ctx.set_clip(rect)`. Each operation uses the caller's existing canvas, clip and overlay. The caller keeps projection, styling, order and any connecting strokes. The helper owns the split and edge flags.

| Operation | Geometry and ink | Maximum cost per call |
| --- | --- | --- |
| `fill_trapezoid(mut ctx, left, right, baseline, ink)` | Two `ui.canvas.Pt` endpoints in increasing x order, a horizontal baseline at or below both points, and `ui.Color` | 2 triangles, 128 bytes |
| `fill_rect(mut ctx, top_left, bottom_right, ink)` | Two opposite corners and `ui.Color` | 2 triangles, 128 bytes |
| `outline_rect(mut ctx, top_left, bottom_right, ink)` | Two opposite corners and `SpatialInk`. Four centered butt strokes can overlap at the corners, so both ink and canvas alpha must be 1. | 4 strokes, 256 bytes |

**A false result leaves the canvas untouched.** Each call checks the entire shape before writing. Reversed bounds, a point below the baseline, invalid color or coordinates, unsupported outline opacity or width, and insufficient capacity all refuse the call. The existing [paint validators](../engine/spatial_paint.blood) bound finite coordinates to ±1,000,000 pt, color channels to [0, 1] and positive stroke widths to 4,096 pt. Zero width or height succeeds without drawing. A single endpoint on the baseline costs one triangle. Equal x leaves any vertical line to the caller.

The preflight checks the worst case **before** Blood culls clipped geometry. A true result can include clipped or empty shapes. Admission covers one call. It gives no guarantee of later presentation or atomicity across multiple shapes. The costs count [64-byte instances](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/gpu/abi.blood#L141-L224) in the existing [128-triangle and 256-stroke canvas](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/canvas.blood#L106-L149). The operations add no retained storage, heap buffer, shader, draw plane or renderer. Clip storage and driver costs are outside the instance counts.

**[Framework exam budgets](framework-exam-budgets.md).** The helpers reuse the fixed canvas arrays (8 KiB of triangle instances and 16 KiB of stroke instances). They add no realized rows (limit 32), hit or presented nodes (128), quads (512) or text runs (128) per projection. The Blood 0.0.26 offscreen replay did not measure peak process RSS (512 MiB limit) or p95 input-to-visible latency (100 ms limit). The frozen 0.0.22 onscreen results do not qualify this lane.

## Why the split matters

The [#251 controls](ordinary-view-paint26.md) showed that setting all sharp flags alone could still double-paint one pixel. Both new triangles use the same ordered AB edge from the right endpoint to the bottom left. Their third vertices are on opposite sides. The [stock Metal shader](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shaders.metal.inc#L434-L478) thus evaluates the diagonal from the same origin and vector, with opposite winding for top-left ownership. No vertex moves. Vertical joins use the same projected point on each side.

## Measured scope and replay

**Offscreen Metal passed 7/7** on Apple M5 Max (Mac17,7), macOS 26.5.2 (25F84), arm64. Blood 0.0.26 (`26b18274`, store `33f2e756`) used [source 5e39bf1](https://github.com/anomalyco/blood/tree/5e39bf1df33b6f948a10ad29dc8060682bf0233d) and the existing portable stage. The [independent consumer](../fixtures/blood26-canvas-faces/metal_tests.blood) uses a headless `ui.app.Runner`, 1× and 2× backing at 100% and 125% UI scale, and actual `Window.read_pixels` bytes. [Measurements](../evidence/blood26-canvas-faces/measurements.txt) and [input hashes](../evidence/blood26-canvas-faces/inputs.sha256) cover this source revision.

| Effective scale | Pixels per strip | #251 zero / sharp misses | New upper / lower misses | Solid pixels checked | Outline byte differences |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1× | 320 | 26 / 0 | 0 / 0 | 1,152 | 0 |
| 1.25× | 520 | 30 / 1 | 0 / 0 | 1,800 | 0 |
| 2× | 1,280 | 18 / 0 | 0 / 0 | 4,608 | 0 |
| 2.5× | 2,000 | 28 / 0 | 0 / 0 | 7,200 | 0 |

The replay imports the [unchanged control view](../fixtures/blood26-view-paint/view.blood) and repeats both positions with the new API. Each full strip spans both diagonals and the x = 19.5 pt join. Both clipped margins stay clear. The acceptance range is **41 ± 1** at 16% alpha. All 8,240 candidate strip samples read 41, including physical (19, 53) at 1.25× where the sharp control read 75.

A separate frame checks the complete rectangular fill, its four-sided clip, empty exterior, both baseline endpoints and a zero-width face. An opaque 1.3 pt outline and two vertical strokes match the four-line reference byte for byte, including the clipped copy and hollow center. The [capacity tests](../fixtures/blood26-canvas-faces/faces_tests.blood) leave one triangle or three stroke slots free and verify refusal without partial writes or drops.

Run from the repository root with the [official pin](toolchains.md) in `BLOOD_PIN`. The archive locks both the engine and its independent consumer.

```sh
copy=$(mktemp -d)
git archive 6bae6014bb14f4a83dd6f24fe6cdafd78e97879d engine fixtures/blood26-canvas-faces fixtures/blood26-view-paint/view.blood patches scripts | tar -x -C "$copy"
"$copy/scripts/mac-canvas-faces26.sh" "$BLOOD_PIN"
scripts/check-invariants.sh
```

**Partial host coverage.** This qualifies the measured offscreen Metal cases only. Web, Linux, Windows, physical scanout and arbitrary subpixel geometry remain unqualified. Keep the current renderer, pin and [Kit path](https://github.com/pyro-swift/vein-ui-kit/blob/d5fdbed4314f607f8f29f0c41d9a067b902ce11f/packages/vein-ui-kit/time_chart_adapter.blood#L35-L61) until [Kit #220](https://github.com/pyro-swift/vein-ui-kit/issues/220) separately passes its consumer gates. Retain that path on refusal or a failed comparison.

Remove these helpers when upstream accepts the same projected shapes without caller tessellation or flags. Substitute those public calls in the fixture, keep the controls, and require the same zero misses, clip bounds, outline bytes, endpoint behavior, atomic refusals and instance budgets on every adopting host.
