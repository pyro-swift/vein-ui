# Auto-fit with a finite content bound (.27, #369)

The [planned grid](../../docs/responsive-grid.md) has two separate decisions:
`max_fit` chooses the number of tracks from the repeated explicit minimum
and gap; the width solver then expands tracks to their measured natural
contributions before distributing positive free room. It deliberately
does not shrink a fixed or intrinsic requirement to match an inadequate
offer, and it does not re-fit after that expansion. An overrun is not
necessarily a rounding error or a renderer defect.

## Existing public construction

For a finite group of one-line controls whose width requirements are
known, declare the repeated minimum as the greatest required width,
including horizontal padding and all permitted font roles. Reserve both
weights before selection changes. Make child controls Fill-width and
choose a positive fractional weight:

```blood
let minimum=0.0f32
for label in labels() {
    for selected in [false,true] {
        minimum=std.num.max<f32>(minimum,
            v.measure_text(label.clone(),font(selected))+padding())
    }
}
let grid=v.open_planned_grid("grid",ui.Box{w:.Fill,h:.Hug,gap:4.0},4u64)
row_content(s,mut v,true)
v.end(move grid)
assert v.grid_plan(ui.GridPlan{
    columns:[ui.GridColumn{min:std.f32.ceil(minimum),fraction:1.0}],
    max_fit:.Some(4u64)
})
```

Given an assigned inner width `W`, repeated bound `B` and gap `G`,
the fit condition for `n` equal columns is `nB+(n-1)G <= W`. If the
bound includes all actual natural demands, the planner can assign equal
tracks from remaining space. The final partial row shares those same
tracks instead of stretching its last few children. This needs no
viewport estimate or stale rectangle query. It prioritizes equal columns
and readable labels over maximizing an unequal-column arrangement.

A wrapping row is appropriate for heterogeneous width policies, but free
space is distributed separately per line; it does not guarantee equal
tracks across lines. For breakable text, the existing MinContent/width
options can lower a natural contribution when that expresses the desired
content policy. They should not be applied to a fixed or unbreakable
control to fake containment. FitContent does not by itself change the
initial auto-fit count. Likewise, a fixed/max track can cap an expansion
but cannot guarantee the content still fits.

The finite-label construction uses the existing bounded draw-time
measurement cache, including the native host's retry before final
placement. Other hosts need an independently qualified measurement
provider (for measured Web see [the draw-time profile](../draw-measure27/README.md)).
For arbitrary nested or unmeasured contents, callers do not have a
public pre-layout intrinsic-width query. If the only permitted automatic
policy is equal columns bounded by their largest current intrinsic
demand, the solver does not currently compute that bound and re-fit for
the caller. A narrow future opt-in could derive that common floor from
the existing width pass before choosing track count and use the same
count in height placement. It must preserve explicit child/track
constraints, bounded scratch and the documented one-column overflow
when the floor is unsatisfiable. The default existing min-preserving
profile stays unchanged. No solver change is necessary for the finite,
measurable controls qualified here.

## Replay

From root, use the [verified 0.0.27 release and source](../../docs/blood27.md)
on arm64 macOS. The direct scene is independent of any widget library.

Both replays expand the pinned toolchain and compiler database into a
disposable stage. Give each invocation its own private temporary
directory and keep only its logs or other needed evidence outside that
directory. For example, from a separately chosen durable log location:

```sh
stage=$(mktemp -d "${TMPDIR:-/tmp}/autofit369.XXXXXX")
TMPDIR="$stage" scripts/autofit-bounds27.sh "$pin27" >autofit-native.log 2>&1
# Historical negative control, if needed, uses a distinct staging directory:
negative=$(mktemp -d "${TMPDIR:-/tmp}/autofit369-negative.XXXXXX")
TMPDIR="$negative" scripts/autofit-bounds27.sh "$pin27" --negative >autofit-negative.log 2>&1
```

Run foreground with the usual disk reserve/timeout guard. After the
command and all its descendants have exited, preserve any additional
evidence from the printed stage, then remove only the private staging
directory allocated for that invocation. Do not accumulate extracted
toolchains or databases, sweep shared temporary roots, or clean live
builds. The gate does not perform automatic filesystem cleanup.

The negative source is preserved byte-for-byte as
[minimum-negative.inc](minimum-negative.inc), SHA-256
`9c5421e80fec2e1f7495d1b3f8e1871011f9f606ba65acbb12ac776ea0c62add`.
Its recorded run used Vein `6f091c2`, Blood
`635fdfc3b31d20361847ba01d5da6d3fd8193937` and the exact
`mac-field-focus` UI digest
`d4e42757ee053aef036fa335cec9f15e1bfe4573b4f32f9bc9205fe8e41f8bb4`.
The original OutlineText/FakeShell test executed 1/1: four tracks from
minimum 86, gap 4, fixed contents 100 / 80 / 92 / 86; measured track
requirements 100 / 86 / 92 / 86 plus 12 gaps = **376** for offer 374.
The observed final edge was 376 vs group edge 374 (2 pt overflow).
It is a characterization of the admitted profile, not a test of a
contained-auto-fit implementation. It was not redundantly rerun for
this native positive replay.

## Native measured result

Same Blood source, `mac-field-focus` digest and 0.0.27 compiler on macOS
arm64 26.5.2; offscreen Metal 1× and Vein `e070dcd`. A separate Hug
control scene matched actual host-measured label advance plus explicit
36 pt horizontal padding within 0.002 pt across all selection roles.

| Label | Regular width | Medium width |
|---|---:|---:|
| Overview | 92.40527 | 93.90779 |
| Settings | 86.07031 | 87.66012 |
| Export jobs | 104.47217 | 106.28078 |
| Details | 77.53906 | 78.79019 |
| Retry | 68.14453 | 69.24436 |

Maximum admitted content width 106.28078 pt, rounded upwards to 107 pt.
In a constant 1000 pt viewport, a weighted 2:1 row assigns a pane with
8 pt padding on both sides.

| Grid offer | Tracks | Each track | Children on last row |
|---:|---:|---:|---:|
| 446 | 4 | 108.5 | 1 of 4 |
| 335 | 3 | 109 | 2 of 3 |
| restored 446 | 4 | 108.5 | 1 of 4 |

All children remained contained; both rows used the same widths and
4 pt gaps. The last row did not stretch. The following sibling began at
the occupied grid height of 64 pt. Current semantic hit geometry matched
the laid-out controls; selection and focus survived the column change.
The stale displayed pick and former target coordinates did not activate
it. Three new clicks and one Enter each delivered exactly one action.

Finally a 97 pt offer cannot hold the explicit 107 pt floor even in one
column. The observed child width remained 107 pt and overflow was exactly
10 pt; no tolerance increase, clipping, or pretend disjoint fit.

The new native case passed 1/1, pristine prerequisites 49/49 and repository
invariants 7/7. The fixed-content negative above is separately preserved,
not attributed to Metal. This proof concerns measured layout, routed input
and semantic geometry, not pixel coverage, physical input or browser
font parity. It changes no profile or runtime.
