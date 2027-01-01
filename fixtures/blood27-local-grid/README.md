# Local reflow under assigned space (Blood 0.0.27)

Run from the repository root:

```sh
scripts/local-grid27.sh "$pin27"
```

This replay uses the opt-in `portable-focus` profile on Blood 0.0.27. It
runs the direct View and retained Tree declarations on the same package,
without a native window or a downstream library.

## Choose the layout by its contract

Use an explicit grid for a fixed column count. Use a planned grid when
the number of tracks should fit the available width and every track has
a caller-specified minimum. Use flow with wrapping for heterogeneous
intrinsic widths.

```blood
let grid = v.open_planned_grid("actions", ui.Box { w: .Fill, h: .Hug, gap: 4.0 }, 4u64)
items(mut v)
v.end(move grid)
assert v.grid_plan(ui.GridPlan {
    columns: [ui.GridColumn { min: 80.0, fraction: 1.0 }],
    max_fit: .Some(4u64)
})
```

The corresponding variable-width declaration applies
`v.flow_options(ui.FlowOptions { bounds: ui.LayoutOptions { wrap: .Wrap },
cross_gap: .Some(4.0) })` after closing the row. Neither declaration needs
the viewport width or geometry from a previous frame.

## Acceptance

A 1000 pt viewport contains a fixed-size panel. Replay widths 300, 332,
331, 400 and 300 pt across three hierarchies: inside the panel, inside an
unpadded Fill wrapper, and inside an identity-only scope.

| Declaration | Width < 332 pt | Width ≥ 332 pt |
| --- | --- | --- |
| Four explicit fractional tracks | One row, 30 pt | One row, 30 pt |
| Planned four tracks, 80 pt per track, 4 pt gap | Two rows, 64 pt | One row, 30 pt |

The sibling starts at the final row's bottom, not an estimated height.

Four Hug buttons with different labels are then replayed inside a padded
pane assigned its space by either a 2:1 fractional grid or a row with
zero bases and grow weights 2 and 1. The group receives 360, 180 and 360 pt
as the parent resizes 570, 300 and 570 pt. Both the wrapping row and planned
grid preserve keyboard focus and place the final button on the first,
later, then first line again. A click at its old center after shrinking
delivers no action; clicks at each fresh center and a final Enter deliver
four actions exactly, with selection controlled by the receiving model.

The separate retained Tree case changes the panel declaration, checks the
same five widths, confirms each frame and uses the actual fourth button's
coordinates. It checks minimum width, focus, sibling placement and exactly
one action per click.

All cases use FakeShell and OutlineText. The planned minimum is a layout
policy, not the intrinsic size of arbitrary labels. Native font ink,
physical keyboard delivery and other renderers are separate acceptance
questions. This is a replay of existing capabilities, not a new layout
module or a runtime change.

## Recorded replay

On macOS arm64, all seven focused layout cases passed: explicit tracks
1/1, planned grid and flow 5/5, and retained Tree 1/1. Stock prerequisite
checks passed 49/49. See the [receipt](../../evidence/local-grid27-focus/receipt.txt)
for pins, fixture digests and raw counts.

The earlier direct View replay on the original 0.0.27 portable stage and
the retained Stable 0.0.26 case supply the declarations without changes.
The focused 0.0.27 replay uses engine tree
`6083a51b92dbbeff2e0d19babcf5d6cd1727b839`, identical at Vein revisions
`6f091c21377ceff3f96b7937dc649501bd09de0e` and
`59675ffc3135cb10821b1fb874f2aa8d5b7839b1`. All 69 preceding profile
definitions and 33 patch digests are unchanged between those revisions.

The result supports using the existing View and Tree declarations on the
qualified 0.0.27 focus profile. It does not establish equivalent native
font measurements or physical interaction.
