# Auto-fit with a finite content bound (.27, #369)

The [planned grid](../../docs/responsive-grid.md) chooses track count using
the repeated explicit minimum and gap. It then expands tracks to measured
natural contributions before distributing free room. It does not re-fit
after an expansion; an overrun can be the result of current min-preserving
policy rather than a rounding error.

For a finite group of one-line controls, set the repeated minimum to the
greatest actual width requirement including padding and all admitted
font weights. Use Fill-width controls and fraction 1 tracks. Given local
offer W, common bound B and gap G, n equal columns fit when
`nB + (n-1)G <= W`. The final partial row shares those tracks. No viewport
estimate or previous rectangle is needed.

## Replay

Use the [verified .27 release and source](../../docs/blood27.md) on arm64
macOS. Give each run its own private staging directory. Save logs outside
it in a chosen durable location:

```sh
stage=$(mktemp -d "${TMPDIR:-/tmp}/autofit369.XXXXXX")
TMPDIR="$stage" scripts/autofit-bounds27.sh "$pin27" >autofit-native.log 2>&1

# Independent historical negative control, if needed:
negative=$(mktemp -d "${TMPDIR:-/tmp}/autofit369-negative.XXXXXX")
TMPDIR="$negative" scripts/autofit-bounds27.sh "$pin27" --negative >autofit-negative.log 2>&1
```

Run foreground under the usual disk-reserve/timeout guard. After the
command and all descendants exit, preserve needed evidence and remove
only that invocation's private staging directory, including its extracted
toolchain and database. Never sweep shared temporary roots. The gate does
not perform automatic filesystem cleanup.

## Recorded negative control

[minimum-negative.inc](minimum-negative.inc), SHA-256
`9c5421e80fec2e1f7495d1b3f8e1871011f9f606ba65acbb12ac776ea0c62add`,
executed 1/1 with Vein `6f091c2`, Blood 0.0.27 source
`635fdfc3b31d20361847ba01d5da6d3fd8193937`, exact `mac-field-focus` UI
digest `d4e42757ee053aef036fa335cec9f15e1bfe4573b4f32f9bc9205fe8e41f8bb4`.
This OutlineText/FakeShell witness offers 374 pt with repeated minimum 86,
gap 4 and fixed contents 100 / 80 / 92 / 86. Four tracks demand
100 + 86 + 92 + 86 + 12 = **376** pt. The final edge was exactly 376 vs 374,
a 2 pt overrun, not floating-point noise. The previously executed source
is retained unchanged; it was not run again during the new native replay.

## Native measured result

Same Blood source, UI digest and .27 compiler; macOS 26.5.2, offscreen
Metal 1×, Vein `e070dcd`. A separate Hug scene matched host measurement
plus explicit 36 pt padding within 0.002 pt for every label and weight.

| Label | Regular width | Medium width |
|---|---:|---:|
| Overview | 92.40527 | 93.90779 |
| Settings | 86.07031 | 87.66012 |
| Export jobs | 104.47217 | 106.28078 |
| Details | 77.53906 | 78.79019 |
| Retry | 68.14453 | 69.24436 |

Bound = ceil(106.28078) = 107 pt. In a constant 1000 pt viewport, a
weighted 2:1 row assigns a pane with 8 pt padding on both sides.

| Grid offer | Tracks | Each track | Children on last row |
|---:|---:|---:|---:|
| 446 | 4 | 108.5 | 1 of 4 |
| 335 | 3 | 109 | 2 of 3 |
| restored 446 | 4 | 108.5 | 1 of 4 |

All edges stayed contained, both rows used equal tracks and 4 pt gaps,
and the sibling began after the 64 pt grid. Semantic hit bounds matched.
Focus and selection survived reflow, stale pick and old target location
were rejected, and three new clicks plus Enter delivered four actions.
At impossible offer 97, even one 107 pt column necessarily overflows;
the observed overrun was exactly 10 pt.

49/49 prerequisite controls, new native 1/1, invariants 7/7.

## Boundary

Existing APIs suffice for this finite measured group. Ordinary wrapping
flow handles heterogeneous widths but does not guarantee equal tracks
across rows. MinContent can lower breakable text demand; a fixed or
unbreakable requirement cannot be lowered just to claim containment.
Automatic count recalculation from arbitrary unknown intrinsic contents
is not provided by the witnessed API.

Other hosts require a qualified measurement provider; see the optional
[draw-time Web profile](../draw-measure27/README.md). This proves native
layout, synthetic routed input and logical semantic geometry, not pixel
coverage, physical input or browser font parity. No runtime or profile
change.
