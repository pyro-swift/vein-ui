# Ordinary views on Blood 0.0.26 · #251

**Reuse Blood for layout rectangles, line strokes and monochrome SVG color. Keep the Mac receipt stage for image retirement.** Adjoining translucent fills still need [Vein #255](https://github.com/pyro-swift/vein-ui/issues/255) before [Kit #220](https://github.com/pyro-swift/vein-ui-kit/issues/220) can remove its triangle construction. This research changes no runtime, package pin or public API.

## What belongs above the renderer

[GPUI Kit](https://github.com/longbridge/gpui-kit/blob/66a90c06cde7e21e109f92ed2ffacf0f82731592/crates/component/src/chart/candlestick_chart.rs#L401-L414) shares the horizontal scale between candles and hover. [Rune](https://github.com/anomalyco/rune/blob/5db734e2097127b1c88eba0c9dcf24111fd91edc/crates/rune-kit-core/src/chart/tests.rs#L140-L149) tests that missing values survive formatting and accessibility as gaps. [Astryx](https://github.com/meta/astryx/blob/8b1632e79a8d4317a003fb935e13f0f8cf19a49b/docs/architecture/theme-tokens.md#L176-L188) distinguishes icon, text and fill colors by surface. Following [Kit ADR 0003](https://github.com/pyro-swift/vein-ui-kit/blob/d5fdbed4314f607f8f29f0c41d9a067b902ce11f/docs/adr/0003-blood-ui-reuse.md), Kit keeps those decisions, asset provenance and interaction. The [shared view](../fixtures/blood26-view-paint/view.blood) receives only geometry, ink and an optional image. It imports no Kit code.

## Decisions and removal tests

| Capability | Evidence and cost | Recommendation and fallback |
| --- | --- | --- |
| Adjoining filled faces | [Blood canvas](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/canvas.blood#L106-L149) admits 128 triangles and 256 strokes per canvas. [Solid triangles](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/canvas.blood#L216-L235) take caller flags. Two joined trapezoids cost four triangles. Both flag choices missed single coverage on Metal. | **Narrow extension** under #255. Keep [Kit's current profile](https://github.com/pyro-swift/vein-ui-kit/blob/d5fdbed4314f607f8f29f0c41d9a067b902ce11f/packages/vein-ui-kit/history_adapter.blood#L20-L39) with the fractional limitation below. Remove the helper once upstream accepts projected faces directly and passes the same zero-miss, clip and capacity tests. |
| Hollow and solid rectangles | [View.rect](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/view.blood#L2993-L2999) with [inward border or fill](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/style.blood#L254-L280) worked on every path below. Two layout leaves emitted two quads. | **Reuse** for ordinary boxes. A layout leaf cannot be emitted inside a canvas callback. Keep the [existing four strokes or two triangles](https://github.com/pyro-swift/vein-ui-kit/blob/d5fdbed4314f607f8f29f0c41d9a067b902ce11f/packages/vein-ui-kit/time_chart_adapter.blood#L35-L61) until #255 supplies a canvas equivalent with matched clips, wick positions and costs. Keep using Blood lines for flat marks. |
| Monochrome SVG | [Stock SVG](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/svg/README.md) resolves a root color through currentColor. One raster per distinct source, size and tint still needs a straight RGBA8 upload. | **Reuse** this input for trusted monochrome templates. Remove the [pixel recoloring loop](https://github.com/pyro-swift/vein-ui-kit/blob/d5fdbed4314f607f8f29f0c41d9a067b902ce11f/packages/vein-ui-kit/native/semantic-svg.blood.in) only after the actual pinned assets pass mask and native placement checks. Keep the verified mesh on refusal, unsupported scales or incompatible source paint. |
| Image retirement | [Stock Window](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/shell.blood#L859-L883) provides upload, replacement and immediate release. The [Mac stage](mac-image-retirement26.md) adds a bounded 256-bit reference set per tracked submission and generation-bound tokens. | **Reuse the stage on qualified Mac windows. Refuse early reuse elsewhere.** Keep one window owner and count current and retiring bytes. [Existing bookkeeping](https://github.com/pyro-swift/vein-ui-kit/blob/d5fdbed4314f607f8f29f0c41d9a067b902ce11f/packages/vein-ui-kit/native/table-image-owner.blood.in#L47-L105) must survive until equivalent demand withdrawal and deferred release live below Kit. Retire the overlay only when stock passes the owned-window gate. Keep glyphs or meshes on unsupported hosts. |

## Measurements

[Recorded observations](../evidence/blood26-view-paint/measurements.txt) · [Input and result hashes](../evidence/blood26-view-paint/inputs.sha256)

Apple M5 Max, macOS 26.5.2 (25F84), arm64, Blood 0.0.26 (`26b18274`, store `33f2e756`), [source 5e39bf1](https://github.com/anomalyco/blood/tree/5e39bf1df33b6f948a10ad29dc8060682bf0233d), [Vein a764b69](https://github.com/pyro-swift/vein-ui/tree/a764b696045e11f37311116249868fc5689325c1) plus this fixture. The [Mac test](../fixtures/blood26-view-paint/paint_tests.blood) compares pristine Blood with the portable, Mac receipt and image retirement stages. The [browser probe](../fixtures/blood26-view-paint/probe.cjs) compares stock JS/WGSL with the triangle, measured text, triangle AA, backing scale and [composition](web-composition26.md) stages in headless Chrome 159.0.8154.113. Both sites run identical Wasm built on the portable stage (SHA-256 `e5e28ba26d9553eddf25b28a095299e55f8efbdbf7622da73c2616cc3ba5b311`). The browser comparison isolates the render host.

Each 128 × 64 pt frame contains two copies of the same red fill at 16% opacity with a shared vertical edge at x = 19.5. The upper copy uses zero flags, the lower uses all three sharp flags. Scan the interior `x = [4, 36), y = [14, 24)` relative to each copy, truncating scaled bounds to integer pixels. Check both clip margins separately. A miss falls outside **41 ± 1** on the Metal alpha channel or the browser screenshot red channel over black. Browser composition is a proxy for coverage. A blank plane fails every interior sample.

| Effective scale | Samples per copy | Metal stock and staged, zero / sharp misses | Stock WebGPU and Canvas 2D | Staged WebGPU, zero / sharp misses | Staged Canvas 2D, zero / sharp misses |
| --- | ---: | ---: | --- | ---: | ---: |
| 1× | 320 | 26 / 0 | Both blank | 22 / 0 | 0 / 0 |
| 1.25× | 520 | 30 / 1 | Both blank | 31 / 0 | 0 / 0 |
| 2× | 1,280 | 18 / 0 | Both blank | 20 / 0 | 0 / 0 |
| 2.5× | 2,000 | 28 / 0 | Both blank | 28 / 0 | 0 / 0 |

Zero-flag Metal alpha ranged from 39 to 41. The sharp copy reached **75 at physical pixel (19, 53)** at 1.25× in both builds, consistent with two layers of 16% opacity. Other sharp pixels measured 41. The [Metal shader](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shaders.metal.inc#L434-L478) handles edge ownership per triangle. The experiment establishes the error without attributing its cause to a particular arithmetic operation. Staged WebGPU zero-flag red ranged from 38 to 41. All other staged browser rows measured 41 throughout. Every clip margin stayed clear. The two border samples and the solid center were blue, the hollow center stayed clear. A successful replay bounds these known defects. The migration requires zero misses.

### Image scope

Mac used 1× and 2× headless backing, each at 100% and 125% UI scale. The browser used matching device scale factors. For the 18 pt arrow, the two Mac profiles produced identical observations.

| Effective scale | Source side in pixels | Peak bytes charged for one live upload |
| --- | ---: | ---: |
| 1× | 18 | 1,296 |
| 1.25× | 23 | 2,116 |
| 2× | 36 | 5,184 |
| 2.5× | 90 | 32,400 |

The 90 px source follows the [Kit pilot](https://github.com/pyro-swift/vein-ui-kit/blob/d5fdbed4314f607f8f29f0c41d9a067b902ce11f/tests/window-semantic-svg-mac/README.md) for a 45 px destination. These charges count one successful upload per fresh window. The comparison also holds two decoded surfaces during the mask check. Parser scratch, frame buffers, driver allocations and GPU residency are excluded. This synthetic icon cannot qualify additional Kit scales or arbitrary SVG.

Every source alpha byte matched the untinted version. A one-byte upload for the same dimensions was refused. The real readback retained a clear exterior, half-alpha shaft (128) and solid green tip (255). Omitting the image cleared the tip. The [staged headless check](../fixtures/blood26-view-paint/binding_tests.blood) refused a displayed binding even for valid pixels. The fixture leaves teardown to window close.

A separate [owned-window replay](../fixtures/blood26-mac-receipts/image_retirement_tests.blood#L79-L141) at Vein a764b69 passed 5/5 on staged Metal. It used a 16 × 16 synthetic image and 2× backing (280 × 180 pt → 560 × 360 px). The first accepted serial was 1. Release stayed deferred through another referenced frame and an unconfirmed clear. An accepted unbind arrived at 3, resize required 4 and hide/restore required 6 before release. The reused slot showed green at 7. Old and foreign tokens were rejected. The red / clear / green captures counted 480 / 0 / 480 opaque colored pixels and 192 / 0 / 192 half-alpha pixels. This tests ownership independently of the arrow's tint.

The Web [transport](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/web/js/window.js#L298-L311) exposes image records. Neither tested [preview renderer](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/web/js/render.js) supplies the ordinary Mac upload and accepted-retirement contract. The [Web fixture](../fixtures/blood26-view-paint/native_probe.blood) therefore declares zero images. **Partial coverage.** Windows, Linux, physical display scanout, chart interaction and release qualification remain untested here.

## Replay

Use the [official pin](toolchains.md) and run from the repository root. The Web build needs Clang, wasm-ld, Node and local Playwright Core. Set `CHROME` and `PLAYWRIGHT_MODULE` to installed paths as needed. Set `OUT` to the Web build's printed evidence directory. The probe writes 16 device-pixel PNGs there.

```sh
scripts/mac-view-paint26.sh "$BLOOD_PIN"
scripts/web-triangles26.sh "$BLOOD_PIN" --view-paint
node fixtures/blood26-view-paint/probe.cjs "$OUT"
```

Run the owned-window test separately and serially in a logged-in Mac session.

```sh
scripts/run-mac-onscreen-gates.sh "$BLOOD_PIN" --image-retirement
```
