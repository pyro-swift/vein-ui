# Stable local width and interaction replay (#299, #301)

Run `scripts/local-grid26.sh <Blood-0.0.26-pin>` from the repository root.
Keep the logs under the printed evidence directory. This is a direct View in a windowless
Scene with FakeShell and OutlineText. Geometry is read through Scene.rect_of only after layout.

The [macOS arm64 run](../../evidence/local-grid-301/) uses Blood 0.0.26 source
`5e39bf1df33b6f948a10ad29dc8060682bf0233d`. The control extracts a fresh
archive. The other two direct cases use the verified Vein patches.
Each runs directly inside
a panel, inside an unpadded Fill column and inside an identity scope.
The viewport stayed at 1000 × 360 pt. One Scene per hierarchy saw panel widths
300, 332, 331, 400 and 300 pt in order. The next sibling began at the bottom
of the fourth cell on every step.

| View declaration | Below 332 pt | At or above 332 pt |
| --- | --- | --- |
| Stock, four explicit fractional tracks | one row, 30 pt | one row, 30 pt |
| Portable stage, same explicit tracks | one row, 30 pt | one row, 30 pt |
| Portable stage, repeated 80 pt minimum, 4 pt gap, max four | two rows, 64 pt | one row, 30 pt |

Explicit tracks preserve their count even when the four cells cannot fit.
Reuse the staged planned grid for this equal-minimum case. The control does
not rule out other stock solutions.

## Interaction under fractional and weighted allocation (#301)

The staged-only interaction matrix uses the same four Hug buttons with unequal labels in
a wrapping row and a planned grid. The two parent declarations are a 2:1
fractional grid and a row with zero bases and grow weights 2 and 1. The
parent width is known at declaration. Its children do not receive that
number as an input. Layout assigns the first pane two thirds of 570, 300
and 570 pt in sequence. The other pane starts at its right edge and gets
the remaining third. With 10 pt padding on both
sides the group receives 360, 180 and 360 pt. Both variants put the fourth
button on the first line, a later line, then the first line again. On each
layout the next sibling starts exactly at the group's and last button's
bottom. Four Tabs select the keyboard target before resizing.

Each variant keeps focus through the width changes. One click at each
current center and one final Enter produce four actions for the fourth
button. A click at its former center after shrinking produces none.
Selection here belongs to the consumer. The declaration never reads
the viewport or the previous layout to guess a child's allocation.

## Retained Tree

A separate replay changes only the declared panel width in a 1000 pt
Tree. It checks the same five widths, the fourth button's minimum and
focus, the next sibling's position, and a single action per click.

Use the existing planned grid for equal minima and a wrapping row for
unequal intrinsic labels. The 80 pt minimum is a caller policy. Ink fit
depends on the active font provider. These tests use synthetic input.
Removing the script and fixture rolls back the replay without changing
the engine, host pins or runtime defaults.
