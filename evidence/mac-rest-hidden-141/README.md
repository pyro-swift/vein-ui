# Mac hidden drawable pilot (#141)

Diagnostic only. No default renderer, pacing or lifecycle behavior changed.

Source: Vein `bf2c82f516004ca02fb7fd2c985f6baebaebf3aa`, Blood `0d07ddcf89721ce27cff19f8a346029fc0f28937`.
Staged Metal SHA256 `b046b572c118ef06979143c5f681d08761450d9f87f0cac9cf54a4ca85ba86fa`;
shell SHA256 `9d4630004dde7f6465180829ecf401d87896f16b832db57717413cdd2c793705`.
Strict C23 diagnostic executable SHA256 `743630b35165bbf388ca4d3684cffa5a93179aebcf45e7436b9d14563d94d2dd`.

One matched pair on Apple Silicon, identical executable and synthetic renderer:
960×680 logical, observed 1920×1360 backing, three drawables, 28 quads,
78 text runs, 59 strokes, four frames at 1Hz, ordinary hide for about 2s,
restore and four more frames. The trim arm alone shrinks the hidden layer
to 1×1 through the existing CATransaction technique used by the upstream
overlay detach path and restores the previous size before reveal. Both
arms verified actual own-window visibility changes, correct restored
geometry, nonzero frame submit duration and clean exit. This is not
physical scanout, a presented receipt or input-authority evidence.

| Arm | Phase | RSS B | Physical footprint B | cumulative CPU µs |
| --- | --- | ---: | ---: | ---: |
| Baseline | Live | 86,327,296 | 316,179,320 | 133,636 |
| Baseline | Hidden | 86,327,296 | 53,904,248 | 146,814 |
| Baseline | Restored | 86,884,352 | 317,080,440 | 235,125 |
| Trim | Live | 86,949,888 | 315,032,440 | 122,552 |
| Trim | Hidden | 87,130,112 | 42,173,304 | 136,815 |
| Trim | Restored | 88,047,616 | 316,113,784 | 189,143 |

Ordinary hide already returned about 250 MiB of physical footprint;
the experimental shrink lowered the hidden point by another 11.19 MiB.
The restored footprint was essentially unchanged. A single pair does
not establish a distribution, threshold, or driver-specific attribution.
Do not infer visible-idle or product overhead improvements from it.

**Decision:** retain as a diagnostic, leave default behavior unchanged.
A hidden-layer shrink does not address the visible product footprint.
Before any integrated change, require repeated matched evidence, actual
native owner safety with pending commands, hidden resize and scale,
restoration receipts and semantic/input lifetime checks. No new timer
or device teardown.
