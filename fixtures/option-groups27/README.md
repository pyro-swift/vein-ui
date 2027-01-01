# Passive groups and option membership regression

A passive named Group around a selectable button is already represented
by the accepted semantic tree. A Group directly within a ListBox can
likewise contain a named set of options. The grouping does not require an
action or another focus target.

This fixture draws the same two choices in two forms: one flat ListBox
with direct options, and the same ListBox with two named structural
columns. It also draws an ordinary selectable button in a passive named
column. The latter is independent of the list and its popup.

The Blood test witnesses the actual current semantic parent, group name,
choice state and Web control projection. It asserts the historical gap:
direct options have choice bits and a list index; grouped options still
retain a real action control but lack those bits and index. The grouped
popup loses the accepted select-only owner because it does not have a
direct Option child. The ordinary passive group has no control or semantic
owner record even though its selectable button has the correct flags.

The browser probe checks the existing host and actual Chromium
accessibility tree, including selected state, keyboard navigation,
acceptance and dismissal. It distinguishes a painted section title from
a named Group with child association. No synthetic hits or mock DOM
controls are used.

Scope: direct public View/Scene/Surface. Native platform bridges and
physical screen readers are not exercised.

## Reproduce

```sh
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" scripts/option-groups27.sh "$pin"
```

The runner builds two previously qualified exact profiles and prints
receipts before cleaning its own private temporary directory.

| Profile | UI digest | Observed |
|---|---|---|
| web-common-roles | e61b8c8c11dd8855cde401880db1770b876080d0d08888ead66f711d554c78bf | 2/2 Surface, 4/4 browser observations |
| web-common-roles-editable | b041f0a4f3732e886d825deeba0c8335555b5259ea35c4bf3f8b8c382c3d7265 | 2/2 Surface, 4/4 browser observations |

Blood 0.0.27 on Mac arm64, Chrome 159.0.8154.113. Both browser profiles
reproduce the gap at 358 and 700 CSS pixels on Canvas 2D and WebGPU.
Both modules are import-free. The pristine controls pass 49/49.
The native-compiled tests are logical Surface observations, not native
OS accessibility.

The observable difference is not a broken option action: flat and grouped
choices can both be focused and selected, reopened and dismissed. The
flat form exposes the ListBox, Option parents, selection and covered
combobox in Chromium AX. The grouped form exposes only ordinary clickable
buttons without the named groups or their listbox; the ordinary selectable
button group also loses its parent. The actual logical Scene still retains
the named structural groups and each option's direct parent and selection.

## Opt-in accepted group projection

Use `web-common-roles-groups` or `web-font-common-roles-groups`, the
successors of the full-reveal pair. Declare a real noninteractive column,
row or stack with an explicit `View.describe_label`; keep its selectable
controls inside that scope. For grouped options, put the named passive
Group directly inside the actual ListBox. No new application declaration
or artificial hit is required. Unnamed, interactive or intervening
non-Group owners are not promoted into a list relationship.

The optional header word 28 counts v2 semantic-owner records. It uses
the existing 64-byte A11yNode format and a complete-copy binder:

```blood
@export("read_surface_group_owners")
pub fn read_surface_group_owners(handle:u64,mut out:[ui.engine.A11yNode])->u32 {
    let .Some(s)=std.hot.try_box_take<State>(handle) else {return 0u32}
    defer {std.hot.box_put<State>(handle,move s)}
    s.surface.copy_group_owners(mut out)
}
```

Record kind 4 describes an accepted named passive Group. Its parent is the
actual semantic parent, and its pad is zero for ordinary selectable
buttons or the accepted list's frame-local index for grouped options.
Grouped option records use the existing passive-option choice bits and
list index, with the actual option's ID, parent, flags and geometry.
The remaining records reuse the existing semantic-owner kinds 1–3.
No actual control record is altered; the v2 plan derives its list
relationships from explicit witnessed group records and enriches only
the semantic copies used by the existing choice plan. The host consumes
v2 if present, never both plans together. Old readers keep word 26 and
legacy control words unchanged. A zero extension count needs no binder.
Nonzero counts require a complete copy and valid UTF-8 ranges. Duplicate
or detached groups/options, wrong parents and missing direct witnesses
are rejected before the accepted DOM is changed.

The host creates nonfocusable, non-actionable named group nodes with
`aria-owns` pointing to real existing controls. The passive list owns
its groups and direct options in the existing control order. No physical
hit, keyboard order or editor route is added to establish membership.

### Combined regression on the full-reveal pair

```sh
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" scripts/web-full-reveal27.sh "$pin" --groups
```

| Profile | Exact UI digest |
|---|---|
| web-common-roles-groups | 9e7a7e6ef30a022916adba80a24e09be256810f4594202b583c29f731a88f6d6 |
| web-font-common-roles-groups | 5a75e0b04132fd61600ab988ec29a6fee9a38a47b1550688f55732a3bcbd01c3 |

On the pre-composition import-free trial, the new Surface tests plus the
existing Surface suite passed 28/28. Chrome passed 4/4 candidate replays
and 8/8 mixed-reader runs at 358 and 700 CSS pixels. Those runs exercised
flat, grouped and mixed option lists, actual membership and selected state,
removal, keyboard return, and duplicate, missing or wrong-parent witness
counterexamples using an actual compiled frame.

The final measured composition stage reproduced both exact UI digests.
The compilation inputs are identical except for the three already
qualified host JavaScript files, so one Wasm (76 IR shards) served both.
Its only imports are the existing two browser font/measurement functions;
the three owner-plane binders are present. The measured runner exercises
the two hosts in the browser. A native-only link attempt was refused
with undefined `blood_web_font_metrics_v1` and
`blood_web_measure_text_v1` symbols, so the measured package is not
claimed as a native test pass.

All eight combined browser replays passed on Chrome 159.0.8154.113,
Canvas 2D and WebGPU at 358/700 CSS pixels, including the registered
font lane. The same app removes the old passive group, opens a pane with
a different named passive selectable group, and uses real Tab navigation
to reveal a previously absent single-line field fully to 32 pixels.
The named group's AX membership remains intact before and after the
reveal; the focused real input accepts text and clears its invalid state.
This composes the prior independently reproduced group and clipped
traversal failures without substituting a new editor or focus route.
Native platform accessibility and physical input remain unqualified.

## Native logical owner compatibility

The native role/input/anchor-flow profiles previously kept the direct
Option witness rule even when the accepted logical tree already described
named Group membership. Their ordinary and outline, field, image, font,
trace, portable and D3D11 successors append `-groups` (the ordinary Mac
field successor includes the existing action-reveal layer). The shared
`passive-group-admission` fragment is bytes 0–2796 of the immutable
`web-passive-groups` patch, exactly its `pkg/ui/a11y.blood` file diff
(SHA-256 `d5135daaad424c2ba6b213c08d98505655e22effcfee33af8c1c77b4c392248f`).
The hierarchy rebase adapts only the context of the existing hierarchy
patch; its engine edit lines are unchanged. The host and existing
profiles are not modified.

Run the paired flat/grouped direct Scene probe, ordered input, mixed
membership, disabled active option pruning and unrelated-owner negatives.
The runner also stages the exact native predecessor chains and proves
legacy declaration compatibility. Supply a verified D3D11 workspace
to include its source-only stage.

```sh
scripts/native-groups27.sh "$pin" "$verified_d3d11_workspace"
```

The direct tests use the public Scene and a fake shell with the native
compiler. They do not verify physical input, AppKit/UIA/AT-SPI or an OS
screen reader. The covered logical owner is not a new native accessibility
action or a change to the native bridge.
