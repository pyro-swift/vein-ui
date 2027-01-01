# Measured text near a line break (#322, #319)

**Retain Blood’s text path.** At 16 pt and width 64.56793, Blood painted one band of
ink and GPUI reported one line. Rune reported two lines and a 0.010195 pt longer
advance. All three fit at 65. Measure the actual face before diagnosing a parent
width error (#174, #305). Neither a replacement shaper nor a change of defaults
follows from these observations.

## Replay

On arm64 macOS 26.5.2 (25F84), use Apple clang 21.0.0 (2100.1.1.101),
Metal access, and Rust 1.100.1. Supply these source checkouts at the exact commits.

| Source | Revision | Independent entry |
|---|---|---|
| Blood | `5efea40fba346e8f81540ba851b9c5e12fbde042` | Mac C ABI, headless Metal, ARC, C23, UI_METAL_TEST |
| anomalyco/rune | `a9c429fe8c2e4815d49437b196edeb5909c634c6` | rune-text layout, default features |
| zed-industries/gpui | `17109f07a5a7f75b484de73404341b40497c957a` | AppleTextSystem and WindowTextSystem, font-kit |

From the Vein root, run each command separately. The Rust examples build in
temporary git archives using Cargo dev mode and each upstream lockfile.
The Metal program uses the native sources directly. No production pin changes.

```sh
p=fixtures/text-comparison
"$p/test.sh" "$BLOOD_SRC" > /tmp/blood322.tsv
"$p/references.sh" "$RUNE_SRC" rune > /tmp/rune322.tsv
"$p/references.sh" "$GPUI_SRC" gpui > /tmp/gpui322.tsv
```

Use the existing [OFL fonts and hashes](../fixtures/font-roles26/fonts/SHA256SUMS).
InterVariable.ttf SHA-256 is
`0be2399ea925f1f83ff974764761da9860ec50742ed29a5d4c1ffd0c5c7ac3a8`.
The first file descriptor selected by the Blood file path corresponds to
Inter-Regular_Thin in CoreText. Request weight 100 in both Rust probes.
Keep default features except tnum=1 for 110088. Use the same logical sizes
16 and 20 (1 and 1.25), and widths 64, 64.56793 (recorded 16 pt Blood
advance rounded to five decimals), 65 and 256 at both sizes. Backing scale
varies separately on Metal only. Each cell is one observation.

## Results

Entries give the unwrapped advance in logical units followed by line counts in
width order. Blood counts are estimates from separated horizontal ink bands
at both 1× and 2×. Each matched an independent CoreText frame count for these
strings. The Rust controls return layout data without painting.

| Text and size | Blood Metal | Rune | GPUI |
|---|---|---|---|
| Wide mill 16 | 64.56793 · 2111 | 64.578125 · 2211 | 64.56793 · 2111 |
| Wide mill 20 | 78.41818 · 2221 | 78.39844 · 2221 | 78.41818 · 2221 |
| 110088 16 | 61.875 · 1111 | 61.875 · 1111 | 61.875 · 1111 |
| 110088 20 | 77.34375 · 2221 | 77.34375 · 1111 | 77.34375 · 2221 |
| e + U+0301 + x 16 | 16.64587 · 1111 | 16.640625 · 1111 | 16.64587 · 1111 |
| e + U+0301 + x 20 | 20.42972 · 1111 | 20.429688 · 1111 | 20.429722 · 1111 |
| A漢 16 | 26.15453 · 1111 | 26.031736 · 1111 | 26.154533 · 1111 |
| A漢 20 | 32.49351 · 1111 | 32.315136 · 1111 | 32.493507 · 1111 |

* **Sizing and shaping (#174, #305).** The proportional result is consistent
  with differing advances. The numeric string at 20 shows a separate break
  policy question for #175. Equal advances produced different line counts.
  Rune's one line alone cannot establish whether a later painter clips it.
* **Fallback (#174).** Rune verifies resolved font bytes and face index.
  GPUI can reconstruct an SFNT, so the control checks the requested ID, index
  and glyf, cmap and gvar tables. Both reject glyph zero or substitution for
  primary samples. A漢 is deliberately excluded from parity. The CoreText
  control adds PingFangSC-Thin. Rust reports a different face or missing glyph
  without identifying its replacement. Blood's actual run names are unobserved.
* **Rebinding (#279).** Replacing slot 16 with IBM Plex Mono Regular changed
  the 16 pt label from 64.56793 to 86.4 at both scales. A fresh slot matched
  the replacement and restoring Inter recovered the original. This checks
  host measurement only. Retained TextField reuse and Rust slot mutation
  remain unqualified.
* **Editing (#250).** Both Rust layouts round-tripped UTF-8 bytes 0, 3, 4
  at both sizes. Blood field offsets hit those bytes in the independent
  CoreText line. This cross-check does not qualify View hit testing or IME.
* **Painting (#161, #175).** The Metal run box starts at (20,8), height 72,
  width as swept. At 16 pt, 1×, the label's ink at the recorded width and
  256 occupied [20,84) × [12,25), 233 nonzero alpha pixels in each.
  Ink bounds measure coverage, not truncation. Early ellipsis needs observed
  replacement text. Overhang needs coverage outside the advance. Neither is
  inferred from line count. Explicit ellipsis, resolved scissor, Rust composited ink and
  clip, prepared-frame byte ownership, native windows and display are unsupported
  here. No performance or cross-host verdict.

## Raw observations

[Blood](../evidence/text-comparison/blood.tsv) sample columns are text, face
slot, backing, size, width, host and CoreText advances, CoreText first baseline
from box top, covered pixels, half-open device bounds (left, top, right,
bottom), band count (row separation over three logical units), CoreText names
and frame lines. Blood exposes no observed baseline here. Binding rows record
original, rebound, restored and fresh advances. Field rows give backing, size,
requested byte, returned byte and x.

[Rune](../evidence/text-comparison/rune.tsv) and
[GPUI](../evidence/text-comparison/gpui.tsv) layout columns are text, size,
width, advance, lines, first baseline and face check. Rune uses its returned
line metric. GPUI reports the primary font baseline offset for a 1.25 em line
height. These are distinct baseline conventions. Caret rows give size, requested
byte, returned byte and x.

## Partial raster evidence

GPUI mask rows report the first glyph of the matched 256-point Wide mill
layout, size, scale, bitmap width, height and count of nonzero alpha bytes.
The Apple platform rasterizer returned 81 covered pixels for W at 16 pt
and 1×, and 218 at 2×. The probe uses zero subpixel offset and dilation.
These isolated masks exclude positioning, compositing and clipping.

Rune's system font mask API takes a system face ID. The bundled layout
control returns font bytes and an index. Resolving Inter again by family
would lose the verified binding. Rune needs an atlas readback tied to that
run. Both Rust renderer controls still need final surface readback and clip
observations before the painting comparison can qualify.
