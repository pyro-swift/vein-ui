# Select-only choice relations

A real button may declare a select-only combobox using the portable composite
role and existing relation fields.

```blood
v.describe_composite(ui.CompositeSem{
    role:.SelectOnlyComboBox,
    expanded:open,
    controls:if open {list_id} else {ui.Id.none()}
})
```

Declare and anchor the actual popup as a `ListBox`, with direct `Option`
children. The existing action, focus, layout and selection declarations still
own their behavior. A closed real button keeps the explicit role even without
a popup. An open relation is accepted only when the current list is anchored
to the actual trigger and contains a visible direct option.

A non-modal backdrop may occlude that real trigger and correctly remove its
control authority. The same accepted semantic tree then exposes the explicitly
declared relation through `SemTree.choice_owners()` outside its ordinary
actionable tree. It contains only the current owner ID, name and verified
relation; it does not appear in `Access.node`, existing native AX updates or
control projection, and cannot claim a press or focus action. The tree rebuilds
these records from current declarations, never from a previous frame. An exact
anchor pair (at most 32 admitted markers) is required before any declared-ID
uniqueness scan or pending owner record.
An explicit or literal current button name is required; hidden child labels are
not inferred.

The option witness may be disabled. A missing/empty or unrelated list,
ambiguous owner ID, hidden/disabled trigger, and active modal do not establish
a covered owner. No other covered node gains visibility or action authority.
Ordinary buttons and editors keep their existing behavior.

## Direct replay

Opt in to `mac-orphan-portal-focus-multiple-lists-inline-anchor-hug-select-only`.
The predecessor `mac-orphan-portal-focus-multiple-lists-inline-anchor-hug`
and all other 76 previous profiles and patch digests remain unchanged.
The new role is not available in those earlier profile declarations.

```sh
scripts/select-only27.sh "$pin"
```

The native Scene fixture exercises the actual keyboard input and frame entry
points, and independently checks:

- Normal visible and covered choice relations, exact stable IDs and popup
  replacement, plus Escape restoring the trigger.
- The current covered owner is absent from native ABI pack-full, control
  lookup and activation/focus routing. Unrelated covered nodes stay absent.
- A same-length controlled name change updates the actual name bytes and
  semantic hash without changing the popup ID.
- Both modal declarations, invalid/removed relations and a disabled trigger,
  an empty list, and an all-disabled visible option witness.

This is direct typed engine semantics only. It does not change existing
host ABI roles, project a covered owner into a browser, claim Mac accessibility
bridge support, or modify popup Tab traversal. A later Web qualification must
consume these records only from accepted frames and preserve the existing
control authority.

The direct engine tests passed 3/3 on the independent semantic candidate
and again on the composed Mac profile and its final bounded-anchor revision, with the modal and wrong-relation
negative cases explicitly requiring a visible list/option witness. The pristine
control passed 49/49. The final complete UI SHA-256 is
`27f85e354c8d882148bdbc3c7e26247c3e2e7133e9a0683dc7333a27a0dedf72`.
Rollback selects the exact predecessor and omits the new role declaration.
