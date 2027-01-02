# Mixed single-line baseline rows (#174)

The isolated [line geometry witness](../line-geometry27/README.md)
found a different surplus-height distribution in measured Web layout
and registered Web paint. Their natural-height baselines agree.
This follow-up asks whether the existing public `Align.Baseline`
row actually paints two sizes on one baseline. No new typography
policy or change to the public API is needed to ask that question.

## Witness

One common Blood declaration uses ordinary `open_row`, Hug text boxes,
the existing registered 12/600 and 14/400 static Figtree roles, and
a 12-point gap. The two natural-pitch and pitch-20 rows use the same
"x" text and compare Baseline with Start alignment. The additional
pitch-20 "Hpg" rows reverse the source order, and the natural-pitch
"Hpg" row keeps the reverse order as an additional positive control.
No wrapping, custom paint, font change, fixed-height row or per-label
offset is introduced.

The identical declaration runs on a real accepted Scene with offscreen
Metal and on the production registered-face Web Surface in both
Canvas 2D and WebGPU. Each backing density (1×/2×) samples actual ink
from the composed output. Native additionally logs actual row and child
rectangles and HostText.line baseline. Native paint baseline is inferred
from the isolated same-font glyph's previously observed baseline-relative
ink edges; it is not a GPU baseline trace. Web logs the actual
alphabetic fillText coordinates and the accepted child rectangles;
the calculated layout baseline uses the already observed provider
metrics and stock distribution. The Web row hull derives from the
child rectangles, not a separate wire rectangle.

An independent ordinary HTML flex row with baseline-aligned zero-height
markers records actual browser baselines and registered platform font
identity. This comparator is not the engine acceptance criterion.
A shared paint baseline is the contract of `Align.Baseline` regardless
of whether its line-height policy matches CSS.

### Predeclared discriminating observations

The exact previous 16 Metal/DOM pairs and 16 Web pairs are bound by
SHA-256 and reused as isolated glyph/metric controls; none are rebuilt.
From those records, native layout is expected to align both the
natural and same-pitch rows. For Web at natural pitch, y offsets
2/0 and baselines 11/13 should agree at 13 relative to the row.
Start alignment is the negative (no offset, a 2-point difference).

At pitch 20, the prior measured Web layout bases are 15.71429
and 15.29412. If the ordinary row uses those bases, it positions
the second font about 0.42017 points lower. Registered Web paint's
local bases were instead 14 and 14.5. If these remained unchanged,
the actual signed painted baseline difference (14pt minus 12pt)
would be about 0.92017 points in a Baseline row, compared with
0.5 in a Start row. In native, both proportional bases were
15.8333. These are predictions, not measurements of the mixed row.

The proof therefore requires genuine rendered runs, the natural
positive and Start negative controls, exact selected font/advances
within prior quantization, and glyph ink consistent with the
independently measured paint positions. A nonzero actual Web
paint delta on Baseline, despite coincident source-derived layout
bases, falsifies same-provider baseline authority. Conversely,
if the actual painted baselines coincide, this proposed failure
is disproved. A named CSS style, equal text-box heights or apparent
ink alignment cannot settle it. Source-order reversal must retain
the signed difference by face; both Web backends must agree.
The run logs the actual explicit-pitch delta rather than requiring
the predicted failure to reproduce.

## Replay

On arm64 macOS, provide the same historical toolchain, Chrome 159,
Node and Playwright Core as the original witness. The two pinned
static WOFF2s are verified against the original manifest.

```sh
LINE_GEOMETRY_FONTS="$font_directory" scripts/web-blood27.sh "$pin27" --mixed-baseline
```

The entry reuses one toolchain preparation and pristine gate, builds
one native scene and one Web Surface, and emits the raw native records
and paired JSONL. If only the browser step needs resuming, verify the
site manifest and use:

```sh
node fixtures/mixed-baseline27/browser.cjs "$out/fonts" "$out/mixed-metal.txt"
```

This is a narrow differential for the existing ordinary single-line
baseline contract. No whole-platform font parity, CSS compatibility
mode, paragraph/wrapping support, field or default change is asserted.

## Observed

The first complete entry passed the pristine 49/49 checks, built one
native probe and one Wasm preview, and returned all 28 native child
records, 28 Web row observations and 14 independent DOM row
observations. Canvas 2D and WebGPU returned identical per-row
geometry, actual fillText coordinates and thresholded ink.

The [recorded row pairs](observed.tsv) report signed 14pt minus 12pt
deltas in logical points. Paint baselines and ink edges are relative
to the row origin; ink edges alone are in device pixels. Native
ink deltas are independently inferred using the corresponding
isolated Metal ink control, not a renderer trace. Both densities
give the same logical conclusion (small floating-point differences
are retained in the TSV).

| Row | Web layout delta | Web paint delta | Native layout / inferred ink delta | DOM marker delta |
| --- | ---: | ---: | ---: | ---: |
| Baseline, natural, x | 0 | 0 | 0 / 0 | 0 |
| Baseline, pitch 20, x | ~0 | +0.92017 | 0 / 0 | 0 |
| Start, natural, x | +2 | +2 | +1.89999 / +2 | +2 |
| Start, pitch 20, x | −0.42017 | +0.5 | 0 / 0 | 0 |
| Baseline, pitch 20, Hpg | ~0 | +0.92017 | 0 / 0 | 0 |
| Same, reversed | ~0 | +0.92017 | 0 / 0 | 0 |
| Baseline, natural, reversed Hpg | 0 | 0 | ~0 / 0 | 0 |

In the explicit Baseline row, Web child tops were 0 and +0.42017
relative to the row. The calculated layout baselines aligned, but
the actual alphabetic paint baselines were 14 and 14.92017.
The accepted child hull was 20.42017 high; native and DOM actual
row heights were both 20. Both native line bases were 15.833323
and their ink indicated a common baseline. The shared Web baseline
contract fails even without comparing Web to CSS or native. Aligning
the Web painter alone to the current layout policy would not promise
the same absolute CSS baseline or row geometry across providers.

For x at pitch 20, the two Web ink ends were 14/15 device pixels at
1× and 28/30 at 2×, relative to the row origin. The mismatch persists
at the actual logical fillText coordinates and under source reorder;
it is not explained by device snapping or a particular string.
Native in this narrow sample preserves its own shared baseline;
it does not establish full native font-role or platform parity.

Observed on macOS 26.5.2 with the exact Blood 0.0.27 profiles
`mac-font` and `web-font`, Chromium 159.0.8154.113, Playwright Core
1.66.1. Native executable SHA-256
`2c9ea7468d7b775781f2b9c21dc03f38b3c5a0372f61fbc7842e9433e01bba70`.
Web Wasm SHA-256
`8dedd3f015f955ae6b06ffc240aa04f40284b57aecbf302d44cd2719b62efdd0`.
No engine policy, ABI, profile lock or default has changed.
