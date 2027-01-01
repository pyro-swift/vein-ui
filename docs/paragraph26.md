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
