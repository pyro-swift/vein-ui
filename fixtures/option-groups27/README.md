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
