# Custom Radio predecessor boundary

This diagnostic uses the frozen Blood 0.0.27 radio-group profile pair.
The four independent modes are horizontal leaf, vertical leaf,
horizontal custom, and vertical custom. A custom item is one real
clickable Row with a painted indicator and label, both explicitly
decorative. The item supplies its own accessible label and typed Radio
checked and selected state. Neither child is an independent control.

```sh
scripts/web-anchor-flow27.sh --custom-radio-baseline <Blood-0.0.27-pin> <new evidence directory>
```

The direct Scene shows the typed declaration, one admitted parent action,
and direction ownership in all four cases. Only the horizontal leaf
receives the existing single-entry qualification. A pointer at the
actual custom indicator reaches the same parent exactly once.

In the current Web host, only the horizontal leaf projects an actual
radiogroup with checked Radio children and a single entry. The vertical
leaf and both custom variants fall back to ordinary buttons with
multiple Tab stops. The horizontal custom variant additionally loses
its explicit left/right direction transport. The vertical variants
retain up/down routing, and all four retain normal pointer activation
and ordinary disabled-member exclusion.

The default runner is a diagnosis, not a release qualification.
To assert the intended behavior independently of the predecessor
outcomes, run the browser with `--require-typed` against the retained
ordinary site (and with `--font --require-typed` against the retained
registered-font site). This mode evaluates actual Radio and checked
semantics, correct orientation, a single selected entry, and explicit
direction delivery in all modes and returns nonzero whenever any is
missing. It does not require any of the predecessor regressions.

Legacy `View.describe_radio`, nondecorative or independently actionable
descendants, overlays, native platform accessibility, and arbitrary
nested control composition are outside this diagnostic.

## Horizontal custom Radio opt-in

The `custom-radio-content` patch extends the existing explicit typed
horizontal Radio group contract. It does not introduce a component or
new host record. Use the `web-custom-radio-content`,
`web-font-custom-radio-content`, `portable-custom-radio-content`, or
`mac-field-custom-radio-content` staged profile for the respective
qualified entry point. Each is a direct additive successor of the
existing radio/roving profile.

The same public declarations work in both native Scene and Web. For
example, after closing a real custom item with visual children:

```blood
let item = v.open_row("option", ui.Box { w: .Fill, h: .Fixed(32.0) })
v.rect("indicator", ui.Box { w: .Fixed(10.0), h: .Fixed(10.0) })
v.decorative()
v.text_box("caption", "Option", .Fill, .Hug, ui.StyleId.none())
v.decorative()
v.end(move item)
v.on_click(.Activate)
v.describe_label("Option")
v.describe_composite(ui.CompositeSem { role: .Radio, checked: .On, selected: true })
```

The enclosing named horizontal row declares `describe_roving_tab` with
its actual preferred member ID. The caller owns selection and direction
bindings as before. A custom item must be an actual named Press
container with explicitly decorative direct visual branches. Any
independent input or scoped key ownership, field, drag, right-click,
scroll, semantic declaration, nondecorative branch, or mixed/untyped
group declines the extended qualification. Ordinary leaf and disabled
behavior, direct parent identity, full visible geometry, and accepted
route checks are unchanged.

```sh
scripts/web-anchor-flow27.sh --custom-radio-horizontal <Blood-0.0.27-pin> <new evidence directory>
```

The runner executes the portable and Mac-field shared Scene entry
points, the ordinary and registered-font Web binders, and explicit
adversarial controls. Its strict horizontal product requirements apply
to the supported leaf and custom modes; the vertical modes remain
explicitly visible diagnostic failures for typed semantics and single
entry. Use `--require-typed` separately to request all four desired
modes (including still unsupported vertical Radio).

This opt-in does not qualify legacy `describe_radio`, vertical Radio
groups, interactive descendants, other native host profiles, native
platform accessibility exposure, or the focus-only Radio experiments.

## Vertical Radio opt-in

A named column can use the same explicit binary Radio and single-entry
declarations as a named row. No alternate widget or navigation binding
is required. For a vertical group the caller can bind Up and Down
through the usual `on_key` calls; no automatic arrow handling is
introduced. Both leaf buttons and the previously qualified inert
decorative custom content use the same member validation. Ancestor and
child authority restrictions still apply.

The staged profiles are `web-vertical-radio`,
`web-font-vertical-radio`, `portable-vertical-radio`, and
`mac-field-vertical-radio`, each directly following the corresponding
custom Radio profile. Only the two Web profiles add the orientation
reader and writer. A Radio member's existing extension word retains
bit 0 for the accepted sequential stop and uses bit 1 for the qualified
column orientation. Ordinary roving records remain 0/1; horizontal
Radio records also remain 0/1. Every Radio in a group must have the
same orientation, with exactly one enabled stop. Orientation is not
derived from geometry. Unsupported words and inconsistent member
relations reject the frame rather than modifying the accepted tree.

```sh
scripts/web-anchor-flow27.sh --vertical-radio <Blood-0.0.27-pin> <new evidence directory>
```

The gate runs both directions of sequential navigation, actual keyboard
direction and pointer activation, disabled and unbound keys, and DOM
and Chromium AX roles, checked values and orientations for all four
leaf/custom horizontal/vertical cases in both Web binders and
renderers. It also executes the native shared Scene cases, ordinary
roving encoding, decorative/authority controls and malformed frame
refusal while preserving already accepted semantic DOM. An old Web
reader accepts the unchanged horizontal records but refuses vertical
records before publishing DOM or observed state. For the opposite
pair, set `HORIZONTAL_RADIO_PROOF` to retained output from the existing
`--custom-radio-horizontal` gate; the new reader must preserve its
horizontal success and earlier vertical fallback. These checks do not
claim forward compatibility of an old reader with a new vertical
frame.

The native results qualify shared routing, not physical OS
accessibility or a native RadioGroup orientation. Mixed groups,
interactive descendants, declared ancestor authority, unsupported
overlays, legacy describe_radio, runtime reorientation of existing
groups, and focus-only inactive Radio remain outside this opt-in's
qualified surface.
