# Bounded paragraph layout on Blood 0.0.26

[Paragraph](../engine/paragraph.blood) is a synchronous reader layout
request. A caller must supply the current owner’s registered LineProfile,
its live font revision and a RichMeasurer that supports every requested
style. Rebuild on any change of owner, profile, environment, width, backing,
source or style. There is no retained cache or implicit presentation.

Spans partition the original UTF-8 string in logical order at Blood cluster
boundaries. The registered role determines weight and face. Sizes,
tracking and line height are logical points before accessibility scaling.
Only LF is accepted as an explicit line break. Use the original source for
reading order, including whitespace and hard breaks, regardless of visual
run order. Failure discards the local layout. Limits are 4,096 bytes,
1,024 clusters, 64 styles, 64 lines and 1,024 output runs. Overflow is
reported to the caller. No ellipsis or clipped output is returned.

Run `scripts/measured-lines26.sh <pin26> --portable`. The fixed measurer
in the [tests](../fixtures/environment/environment_tests.blood) checks
line geometry and refusal only. It cannot qualify glyph clusters or
decorations for a renderer. A renderer must reject unavailable styles
before layout, including unsupported italic, underline and tracking.
This path does not alter retained Text, Button or editable Field.

## Matched reader specimen

Run the full [measurement gate](../scripts/measured-lines26.sh) on
macOS arm64 or Linux x86_64 with `--linux` on Linux. The
[native fixture](../fixtures/font-roles26/paragraph_tests.blood) measures
every nonempty substring of the short ASCII specimen within each hard
line using the same window, point size and face as paint. This exhaustive
test table is intentionally limited to the specimen. It is unsuitable
for application text. Runs refer directly to the original UTF-8 buffer.
White marks regular Figtree and green marks bold. Both hosts use a dark
clear color checked at the final pixel.

The native specimen covers two densities, two font scales and wide,
narrow and restored layouts. Mixed-script paragraphs and physical
accessibility still require separate verification.

## Compare native baselines and line breaks

The [reference trace](../evidence/paragraph-175/chrome.log) is the original
Chromium 159.0.8154.113 capture from 6d9bb2d3931846576483b5d274ab07ad8c2fbd5f.
The Metal and software Vulkan traces contain the paragraph rows from the
Blood 0.0.26 runs at d17a6ae. Each host measures 12 frames and 28 lines.
Check the baseline within one logical point, the presence of regular and
bold ink on each line and exact restoration after narrowing.

```sh
python3 fixtures/font-roles26/check_paragraph.py evidence/paragraph-175/chrome.log \
    evidence/paragraph-175/metal.log evidence/paragraph-175/linux.log
```

Pass the gate's fresh paragraph.log files in place of the native traces
to check another build. To regenerate the browser reference, set CHROME
to the executable and PLAYWRIGHT_MODULE to a local playwright-core module,
then run `node fixtures/font-roles26/paragraph.cjs` and capture stdout.
The comparison uses browser CSS for the same ASCII specimen. It does
not exercise the Blood Web renderer.
