# Triangle coverage and composition

The existing [triangle edge gate](../web-triangle26/) qualifies
analytical WebGPU coverage separately from the standard Canvas path.
[Web composition](../../docs/web-composition26.md) intentionally
changed WebGPU to encoded premultiplied sRGB so direct and
Canvas-interleaved Web drawing agree; native GPU composition
remains linear. The optional Metal plain-quad path in #296 is
not a triangle capability.

This witness separates geometric coverage from color composition
on the actual retained public `View.tri` path. It neither asserts
that one color space should become the default nor creates a
new renderer, mesh primitive or component.

## Specimen and independent oracle

A single flat neutral triangle shape, with all edges soft and
local logical vertices (8, 10.25), (56, 10.25), (8, 58.25),
is repeated in four disjoint 64×64 cells. The first has no
background, the second opaque white, the third opaque gray
(#808080), and the fourth opaque white with the same black
triangle's source opacity reduced to 0.5. There are no labels,
transforms, gradients, clips, overlays or overlapping triangles.
Native and Web run the same Blood declaration. The accepted
TriInst coordinates, premultiplied vertices, metadata, and
empty/no-background lane must agree.

At a horizontal-edge sample well clear of the other two edges,
the one-physical-pixel analytical transition predicts coverage
0.75 at 1× and 0.5 at 2×. The black triangle on transparent clear
gives an independent measured coverage byte A, with RGB zero.
Outside and interior pixels establish alpha 0 and 255. A second
sample along the same edge must agree. Blending cannot explain an
alpha discrepancy, so the Metal and WebGPU alpha values must
match within one code value and match analytical coverage.
A failed coverage comparison blocks color-space attribution.

For each opaque destination, use the independently observed
background byte B and measured A (multiplied by the cell's
source opacity for the half-opacity control). The two predictions are

- encoded: `round(B * (1 - A/255))`
- linear: `round(255 * encode(decode(B/255) * (1 - A/255)))`

where encode/decode are the standard piecewise sRGB functions.
The predicted white-edge values are approximately 64 versus
137 at 1× and 128 versus 188 at 2×. The fourth cell provides the
same strongly divergent predictions even at full interior
coverage, independent of AA. Allow two byte values for target
quantization. For a claimed color-space divergence the actual
pixel must match its own prediction, not the competing one.

Canvas 2D is recorded separately with its own transparent alpha
measurement and encoded oracle; no cross-renderer exact AA
claim is made for the standard path rasterizer.

## Replay

On Apple silicon with the historical Blood 0.0.27 compiler,
Chromium, Node and Playwright Core:

```sh
scripts/web-blood27.sh "$pin27" --triangle-composition
```

One preparation and pristine gate build a headless Metal
probe using the existing locked `mac` profile and one Wasm
Surface using the existing locked `web` profile. The native
probe reads the actual framebuffer; the Web driver captures the
actual composed surface with transparency preserved and inspects
the accepted triangle plane. No app-side shape rasterizer is
involved. The JSONL records actual values and both predictions
before classification. If the browser step alone needs resuming,
verify the site checksum manifest and run:

```sh
node fixtures/triangle-composition27/browser.cjs "$out/triangle" "$out/triangle-metal.txt"
```

An existing `Style.srgb_blend` flag is an opt-in plain-quad
composition contract only; it does not affect triangle ink
packing or the Metal triangle pipeline. The probe requires no
change to that contract. If the measured coverage matches but
opaque-edge output follows the different compositing predictions,
that is evidence of a color-space policy difference, not missing
triangle edge AA. Whether an explicit triangle-specific
compatibility capability is warranted is a separate decision.

This scope does not establish equality for arbitrary gradients,
overlapping/adjacent mesh edges, transparent destinations with
colored ink, clip stacks, physical displays, other native hosts,
or mixed sharp-edge translucency.

## Observed

The exact entry passed 49/49 pristine checks, produced one native
executable and one 75-shard Wasm build, and completed six actual
renderer/density observations. Their accepted triangle packets
were identical. Transparent alpha reached 191 at the 1× edge
and 128 at the 2× edge in all three renderers; clear and covered
interior values were 0 and 255. Both horizontal-edge samples
agreed. These measurements independently establish equal coverage
for the specimen.

| Renderer | DPR | White edge | Gray edge | Half-opacity interior |
| --- | ---: | ---: | ---: | ---: |
| Metal | 1 | 137 | 66 | 188 |
| WebGPU | 1 | 64 | 32 | 127 |
| Canvas 2D | 1 | 64 | 32 | 127 |
| Metal | 2 | 188 | 92 | 188 |
| WebGPU | 2 | 127 | 64 | 127 |
| Canvas 2D | 2 | 128 | 64 | 127 |

All 90 opaque sample observations matched their respective
linear or encoded prediction within one code value, without
changing the predeclared tolerance. The competing prediction
was strongly rejected at the white edge and at the fully
covered half-opacity interior. [Observed raw summary](observed.tsv)
also records the half-opacity edge and maximum oracle error.
The one-byte difference between the two Web renderers at the
2× white edge is within the target quantization allowance.

The same geometry thus differs even when alpha coverage agrees
and when the sample is fully covered. This is a compositing
policy distinction, not an analytical soft-edge coverage defect
in this case. It does not imply that arbitrary Canvas AA
matches Metal or WebGPU.

Observed on arm64 macOS 26.5.2, Blood 0.0.27, Chromium
159.0.8154.113, Playwright Core 1.66.1. Native executable SHA-256
`81f65a3aab3ba328167eb09fb2903b34f913691f6b1345581f4440f85eaa75d1`.
Web Wasm SHA-256
`dc665256f56c6103be256524f47aca934ac1ec2c3448678a2f4852fdd2e618b3`.
The locked `mac` and `web` profiles, all engine code, and
all existing defaults remain unchanged.
