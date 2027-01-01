# Local width control for #299

Run `scripts/local-grid27.sh <Blood-0.0.27-pin>` from the repository root.
Save stdout outside the temporary stage. This is a direct View in a windowless
Scene with FakeShell and OutlineText. It uses only Scene.rect_of for observation.

On macOS arm64, Vein c7d3144 plus this fixture, Blood source
`635fdfc3b31d20361847ba01d5da6d3fd8193937`, portable UI digest
`a2f3f002ad1a99b4a7c133367414592912559f8cafd4d3ceba7d0cf0f9ea28fc`,
all three cases matched the following predictions. Each ran directly inside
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
not rule out other stock solutions. Heterogeneous text, flow, late allocation
by weighted parents, focus and action delivery still need separate checks.
This probe changes no runtime defaults or pins.
