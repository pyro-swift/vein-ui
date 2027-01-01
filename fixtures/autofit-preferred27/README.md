# Preferred fit for a fractional auto-fit column (.27, #411)

A positive hard track minimum must keep its meaning even when the local offer
cannot fit it. A preferred width used for selecting equal track count is
different: callers with shrinkable content can let one undersized track fit
the local offer.

Use the optional profile's `GridPlan.preferred_fit` with one fractional
column and `max_fit`. For example:

```blood
ui.GridPlan {
    columns: [ui.GridColumn { min: 0.0, fraction: 1.0 }],
    max_fit: .Some(4u64),
    preferred_fit: .Some(preferred)
}
```

If enough room exists, `preferred` plays the same fitting and
initial-allocation role as the old repeated minimum. It must be positive,
finite, at least the hard minimum, and no greater than an explicit column
maximum. This mode does not admit explicit cell coordinates, and it needs a
fractional column. In the one-column case below the threshold, that track
receives `max(column.min, local_content_offer)`; normal child sizing and
constraint resolution still apply. A deliberate fixed or explicitly bounded
child may overflow, and the default hard-minimum contract is unchanged.

The public View replay uses independently measured one-line button labels,
both selected and ordinary font weights, a weighted containing row, and a
Fill wrapper. It checks equal tracks including a partial final row, stable
focus/selection and accepted bounds over ordinary, narrow, wide and
restored offers. It reads actual Metal pixels and routes paired inside/outside
pointer events. The OutlineText/FakeShell replay covers the same solver and
explicit hard column/child floors without claiming GPU pixels.

## Replay

Use the [pinned .27 release and source](../../docs/blood27.md) on arm64 macOS.
Use an owned disposable directory, save logs outside it, and remove only
that invocation's staging directory after the command and descendants exit.

```sh
stage=$(mktemp -d "${TMPDIR:-/tmp}/autofit411.XXXXXX")
TMPDIR="$stage" scripts/autofit-preferred27.sh "$pin27" >preferred.log 2>&1
negative=$(mktemp -d "${TMPDIR:-/tmp}/autofit411-parent.XXXXXX")
TMPDIR="$negative" scripts/autofit-preferred27.sh "$pin27" --parent >parent.log 2>&1
```

The parent replay uses the same View declaration and checks with the former
hard-minimum plan, not a missing API compile error. The separate wrapped
flow control distributes free room per line rather than preserving equal
track widths across a partial final row.

## Measured result

With Blood 0.0.27 source `635fdfc`, the native predecessor at Vein
`41d66d0` gave a measured threshold of 162 points. A 100-point offer
painted the entire 162-point action, accepted a pointer 4 points outside
the owner, and exposed that expanded semantic rectangle. This was the
expected hard-minimum behavior. Wrapping flow gave 164.6667-point full-row
tracks and 249-point final-row tracks in the independent control.

The optional preferred-fit profile kept all one-column actions at 100
points, the owner and semantic right edge at 108, and rejected the outside
pixel, pick and pointer activation. A 502-point offer formed three equal
164.6667-point columns; at 668 points, four equal 164-point columns.
Restoring the earlier width restored the earlier rows and bounds. The
selected action remained focused and accepted inside clicks and Enter;
stale picks did not activate it. Direct and Fill-wrapped weighted offers
both passed. The earlier #369 hard-minimum witness also passed unchanged.

On the exact portable profile, OutlineText/FakeShell confirmed equal full
and partial rows, synthetic input and logical semantic bounds. The
explicit 200-point legacy track minimum, 220-point fixed child,
120-point opt-in hard column minimum and 120-point explicit child bound
continued to overflow where required. Invalid preferred declarations
were rejected. The native field and portable successors are qualified by
these receipts. The same shared declaration's later
[paired browser replay](../web-preferred-fit27/README.md) qualifies the
explicit combined Web profiles separately. No Windows, Linux or
physical-display result is inferred from source compatibility.
