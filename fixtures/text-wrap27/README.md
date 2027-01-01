# Draw-time width vs intrinsic layout (#305)

This is a characterization of Blood 0.0.27 with the optional Vein profiles.
It uses [one scene](view.blood), no component package. Each face gets two
wrapping rows: explicit `View.measure_text` plus padding, then `.Hug`.
The labels have the same scalar count but different advances. At 13 logical
units, each button adds 42 for padding. Two buttons share one row if their
widths plus 4 gap and 16 outer padding fit. The test checks actual y coordinates,
not just a predicted breakpoint.

## Result

**At 216, only explicit Web widths wrapped.** At 206 every pair wrapped;
at 230 every pair fit. All 72 pairs followed the width rule. Chrome
Canvas 2D and WebGPU returned matching widths and row positions. These are
button widths including padding for Overview / Settings at 216.

| Face | Metal draw and Hug | Web Hug | Web draw |
|---|---:|---:|---:|
| System regular | 98.40527 / 92.07031 | 98.4053 / 92.0703 | 104.4 / 104.4 |
| System medium | 99.90779 / 93.66012 | 99.77 / 93.5197 | 104.4 / 104.4 |
| Figtree 400 | 97.07608 / 90.85695 | 97.076 / 90.8569 | 104.4 / 104.4 |
| Figtree 500 | 97.83057 / 91.23342 | 97.8305 / 91.2334 | 104.4 / 104.4 |

Figtree 500 needs **209.06399** on Metal and **209.0639** with Web Hug.
Web draw uses `8 × 7.8 = 62.4` for both strings, so it needs
`2 × (62.4 + 42) + 20 = 228.8`. Its buttons start at y=228 and 256,
versus 280 and 280 for Web Hug. This is a measurement-path difference
within one browser, not evidence of a rendering error.

Check widths against each host's own reference within 0.02 logical units
to allow for serialization and float rounding. Require exact row agreement
with the fit rule. The observed Figtree Hug differences were below 0.001;
this is not a universal cross-host tolerance. System roles do not pin the
same font bytes. The shared [Figtree file](../font-roles26/fonts/SHA256SUMS)
was registered in slots 16 and 17 at 400 and 500 on both hosts. Registration
and CSS paint selection do not identify every resolved glyph run.

## Replay

Recorded on macOS 26.5.2, offscreen Metal and headless Chrome
159.0.8154.113 at 1×. Profiles: `mac-font` and `web-font` from the
[0.0.27 manifest](../../patches/blood-v0.0.27-profiles.json) at `6f091c2`.
No physical display, raster parity or other host qualification.

Use the [historical toolchain](../../docs/blood27.md) on arm64 macOS with
Metal, Node, Chrome and Playwright. Set `CHROME` and `PLAYWRIGHT_MODULE` to
the local executable and module. From the repository root:

```sh
scripts/web-blood27.sh "$pin27" --wrap
# Use the directory printed after "Wrap evidence:".
node fixtures/text-wrap27/browser.cjs "$out"
```

The Mac probe reads the submitted scene's rectangles and checks them against
`Window.measure_text`. The browser reads the host's inline accessibility
rectangles before CSS layout rounding, observes Canvas fonts during paint
and compares intrinsic widths with a separate Canvas context. Registered
Web faces reserve protruding ink via `registeredTextExtent`; stock faces
use advance. The browser deliberately checks the historical draw fallback.
Change that expectation when qualifying a new host.

## Measurement ownership

* On Mac, `Scene.step_host_with` [prepares a live cache and retries
  draw](https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/step_host.blood#L11-L31).
* In the [measured Web path](../../patches/blood-v0.0.26-web-measured-text.patch)
  with its [0.0.27 rebase](../../patches/blood-v0.0.27-web-measured-text.rebase.patch),
  `Surface.step_measured_with` calls `Scene.step_probe_with`. This prepares
  **headless** measurement before draw, then supplies `ProbeHostText` for
  layout. [A zero handle returns the fallback without queuing a miss](https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/text/measure_cache.blood#L319-L321).
  Neither switching the compositor nor registering a font supplies the
  missing draw-time cache resolution.

Use intrinsic wrapping when the intended rule is to fit the actual labels.
A host-accurate draw query belongs in the measured Web adapter. It should
resolve misses before committing a frame, not compensate in a widget or
bias a wrap comparison. Finite padding, minimums and which weights to
reserve remain caller policy.
