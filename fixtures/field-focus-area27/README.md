# Field focus area investigation (#465)

This is a regression witness for the current public interfaces, not an
implementation of a focus-area declaration. It uses a 300 × 48 bordered
row, 8 pt inner padding, a decorative 16 × 16 glyph, two 8 pt gaps, a
filling 32 pt high single-line field, and a disjoint 24 × 24 trailing
action. The same geometry is used for all four variants. The field's
existing masked Focus/Blur callback controls the row's border color; it
does not add a focus owner or input action.

The desired behavior is that a completed click on the glyph, either gap
or the outer inset may focus the current field without changing the
selection of an already-focused field. A cancel, outside drag, or click
with a disabled, missing or replaced target must not delegate focus.
Clicking the field itself keeps ordinary text behavior. The trailing
action keeps its own behavior. Only the field and action enter Tab or
interactive accessibility order.

## Existing alternatives

- Ordinary row: no additional declaration.
- `on_click` on the row, calling `Cmds.focus(field())` upon the message.
- Masked row `on_input`: sends a message on left Down and delegates on Up.
  This intentionally witnesses the raw capture contract, not a second
  application-specific gesture recognizer.
- `on_click` plus `decorative` on the row.

The source contract explains why the alternatives require an independent
owner. See the pinned [View.on_click and View.on_input](https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/view.blood),
[hit projection](https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/routing/projection.blood),
[role and membership](https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/routing/authority.blood),
[route and Tab projection](https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/routing/routes.blood)
and [decorative subtree semantics](https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/a11y.blood).
The stock [on_click tests](https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/routing/on_click_tests.blood)
already expect a clickable row to have an actionable accessibility role.
`request_a11y_focus` is explicitly not keyboard focus. Making the field
rectangle cover all gaps instead is a different layout and does not meet
the disjoint-bounds premise here. #334 remains separate.

## Replay

Use the pinned Blood 0.0.27 compiler/source. On Apple Silicon the script
builds the actual ordinary Web preview and runs the shared declaration on
the `mac-field-vertical-radio` native profile. The Web profile is the
current optional field-presentation disabled successor.

```sh
scripts/web-blood27.sh "$pin27" --field-focus-area
node fixtures/field-focus-area27/browser.cjs "$out"
```

The native tests present offscreen Metal frames and issue actual public
Scene input operations. The browser exercises pointer Down/Up, physical
mouse moves, synthetic pointer cancel, DOM selection, actual Tab and
Chromium's accessibility tree under Canvas 2D and WebGPU. A separate
public binder changes only the fixture model during a held press, and
reads accepted focus and owner generation. The engine's input route is
unmodified. The native tests perform the same target changes directly in
the fixture model.

## Observed result

Chrome 159.0.8154.113, arm64 macOS, Blood 0.0.27. Native tests 2/2;
all eight browser variant/backend journeys completed. The original gap
points had no accepted control. The ordinary field and trailing button
retained their focus and activation.

| Variant | Native Tab order | Web Tab / interactive AX | Gap Down → Up |
| --- | --- | --- | --- |
| Ordinary | field, action | field, action | none → none |
| Row click | row, field, action | row button, field, action | row → field |
| Raw row input | row, field, action | row button, field, action | row → field |
| Decorative row click | row, field, action | no exposed children | row → field (native) |

The native raw input row has an accepted control despite having no
accessibility node in this profile. Its Web counterpart has a button
role. Direct child field and action clicks still work in the first three
variants; this is not a child-click regression. The row click alternative
does not dispatch its message on cancel or outside drag, but leaves the
extra row focused. The raw handler delegates even on an outside release
after a drag, consistent with its capture contract.

With a live selected range [0,4], an ordinary gap press drops keyboard
focus and the current range. Both row handlers transfer focus to the row
on Down. On Up, native focus returns to the field with [10,10]; the Web
host restored [0,4] on this precise selected-range journey. That restore
does not remove the intermediate wrong focus owner or extra Tab stop.
The decorative variant removes real accessibility children rather than
removing the underlying native input routes.

Disabled-before-Down, disabled-while-held, missing-while-held and a
different replacement key all leave the original target unfocused, but
the parent click message still runs. When the field is retired and a
new owner with the same logical ID is admitted while the row press is
held, the parent message focuses the replacement on native and both
Web binder replays. This is a genuine owner-generation change, not a
rename. A parent message calling `Cmds.focus` cannot carry the old
gesture's field authority.

## Missing capability

Only a pointer-tap delegation relation from accepted unoccupied row
space to an existing field is missing. Do not create a second control,
Tab entry, accessibility node or edit owner. Resolve the relation from
the accepted geometry and admitted field owner; use the existing child
hit precedence. Down must not change focus or text selection. Up may
focus only after rechecking the same eligible relation, field generation
and gesture; moving beyond the tap/capture policy, cancellation,
occlusion, disablement or replacement must retire the pending gesture.
If the field is already focused, leave its live selection untouched.
Otherwise use the existing non-coordinate focus path, not the
coordinate field hit/selection routine. The border styling remains
independent from this pointer capability.

This is a design hypothesis, not an admitted API or a qualified engine
change. OS-level native pointer/AT, physical IME, transforms and complex
clipping are outside this bounded fixture. No production or profile
changes.
