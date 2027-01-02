# Ordinary single-line baselines (#174)

At pitch 20, both sizes put the baseline at **15.8333** in native layout
and **14** in Chrome. The difference exists before Metal rounds to a
device pixel. A fixed shift would break the natural-pitch control.

| Static Figtree | Pitch | Native height / baseline | DOM height / baseline | x ink end, Metal / Chrome (1×) | Same (2×) |
|---|---|---|---|---|---|
| 12, weight 600 | Natural | 14.4 / 11.4 | 14 / 11 | 11 / 11 | 23 / 22 |
| 12, weight 600 | 20 | 20 / 15.8333 | 20 / 14 | 16 / 14 | 32 / 28 |
| 14, weight 400 | Natural | 16.8 / 13.3 | 17 / 13 | 13 / 13 | 27 / 26 |
| 14, weight 400 | 20 | 20 / 15.8333 | 20 / 14 | 16 / 14 | 32 / 28 |

Each native point corresponds to one CSS pixel here. Ink ends are exclusive,
in device pixels from the line top. [All 16 pairs](geometry.tsv) include
an ascender and descender control, Hpg.

## What moved

* **Layout.** The native host reports ascent/descent of 11.4/3 and
  13.3/3.5, with zero leading. For these positive surpluses the ordinary
  untrimmed path distributes extra space in proportion to ascent. Splitting
  it equally instead would predict 14.2 and 14.9 from the same native
  metrics. Neither is a browser measurement. An empty, zero-height
  baseline-aligned inline block after the text gives the actual DOM
  baseline: its top minus the containing block's top. This measures the
  final position, not how Chrome quantizes ascent, descent or extra space.
* **Rounding.** Native resting glyphs snap to whole device pixels.
  `snapPx` predicts this from `round(base × dpr)`; it is not a GPU trace.
  From natural pitch to 20, both edges of both samples moved by exactly
  the predicted change on Metal and by the observed DOM baseline change
  on Chrome, in device pixels. The CSS controls use `normal` and `20px`.
* **Ink.** At 12/600, 2×, pitch 20, x occupied [20,32) on Metal and
  [15,28) on Chrome. Relative to their respective baselines those spans
  are [−12,0) and [−13,0). One edge still differs by a device pixel.
  Thresholded coverage cannot distinguish rasterization, compositing and
  clipping. It is not a direct measurement of the baseline.

## Replay

On arm64 macOS with Metal, provide the [historical toolchain](../../docs/blood27.md),
Node, `CHROME` and `PLAYWRIGHT_MODULE`. Pass a directory containing the
two static Latin WOFF2 files in [SHA256SUMS](SHA256SUMS). The variable
font in the older fixture is not a substitute.

```sh
scripts/line-geometry27.sh "$pin27" "$font_directory"
```

Recorded on macOS 26.5.2, Blood 0.0.27 `mac-font`, Chrome 159.0.8154.113,
Playwright Core 1.66.1. The script verifies both files, registers them
per window, checks the ordinary Hug box against HostText.line, and reads
back offscreen Metal. Headless Chrome loads the same bytes with FontFace.
The browser checks the selected PostScript name and glyph count. Native
registration, metrics and advance checks do not identify every native
glyph run. The DOM range width and native advance must agree within 0.02
logical units for these samples, allowing for fractional layout rounding.

In the TSV, pitch 0 selects each host's own natural line. Only top/end
columns and snapPx are in device pixels. Both scans count green ≥ 16
on white text over black, from the framebuffer or the DOM screenshot.
No physical display, multiline, other browser, or change of defaults.

## Actual measured Web differential

With the same static fonts and local Web toolchain, run:

```sh
LINE_GEOMETRY_FONTS="$font_directory" scripts/web-blood27.sh "$pin27" --line-geometry
```

This builds only the registered-face `web-font` preview. The page uses
the production `openWindow` and `renderer` bindings directly, drawing
the accepted Wasm Surface frame in both Canvas 2D and WebGPU. There is
no alternate text layout or CSS label paint. The eight specimens are
individual 64×40 cells with the original inset. Each backing density
selects the matching eight rows of the hash-bound historical Metal/DOM
TSV; it does not rerun or replace that historical measurement.

Record the provider's font-box ascent/descent, the accepted run box,
the actual alphabetic `fillText` baseline in logical coordinates and
thresholded composed screenshot ink. The View baseline is also
calculated from the measured font box and the stock untrimmed surplus
rule; it is not a separate runtime observation. Both backends must
agree on accepted geometry, measured metrics and emitted baselines
within 0.02 logical points. Reject missing specimens, a different Chrome build, wrong registered
role/size/advance, unsupported backends, invisible ink and wrong origin.
Keep the historical column values unchanged.

Use natural pitch as the identity control. If Web geometry/paint
already agrees with DOM at explicit pitch while native differs, isolate
the native layout policy first. If the View baseline and Web paint
differ even with the same provider, qualify a coordinated layout/paint
contract rather than treating DOM spacing as a renderer offset.
Do not require pixel-identical ink, hide the logical differences, or
choose a line-distribution policy from these two pitches alone.
Contraction, trimmed multiline, physical displays and a new policy
are outside this first differential.

### Observed

The [32 Web observations](web-geometry.tsv) are paired to the original
16 rows; both Web backends returned identical geometry and thresholded
ink for these samples. The file stores one row per pair.

| Face | Pitch | Native ascent / descent | Web ascent / descent | Native baseline | Web View baseline (calculated) | Web paint baseline | DOM baseline |
|---|---:|---|---|---:|---:|---:|---:|
| 12/600 | Natural | 11.4 / 3 | 11 / 3 | 11.4 | 11 | 11 | 11 |
| 12/600 | 20 | 11.4 / 3 | 11 / 3 | 15.8333 | 15.7143 | 14 | 14 |
| 14/400 | Natural | 13.3 / 3.5 | 13 / 4 | 13.3 | 13 | 13 | 13 |
| 14/400 | 20 | 13.3 / 3.5 | 13 / 4 | 15.8333 | 15.2941 | 14.5 | 14 |

This exposes a disagreement within measured Web: the ordinary View
uses a proportional surplus, but the registered paint path centers its
font box. The provider also rounds the natural font-box metrics
differently from native. At 14/400 and pitch 20 the browser DOM marker
is another half point above Web paint, consistent with different
baseline quantization. All Web ink edges agree with DOM except that
14/400 at pitch 20 is one device pixel lower at each density. Equal
leading alone therefore cannot qualify exact CSS equivalence.

The Web build passed its pristine controls and produced both required
measurement imports. Headless Chrome initially aborted within the
restricted execution environment. The browser replay was resumed
against the unchanged, hash-verified site and passed on Chrome
159.0.8154.113. To resume without rebuilding, verify the generated site's
manifest and run `node fixtures/line-geometry27/web.cjs <output>/fonts`.
No engine code, defaults, line geometry ABI, wrapping or rendering
policy has changed.
