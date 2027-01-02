# Select-only required state and independent hint

This diagnostic composes the existing [field metadata](../field-owners27/README.md)
and [select-only owner](../choice-owners27/README.md) declarations on a real
ordinary trigger. The predecessor diagnostic and its opt-in successors
qualify required state and independent current hints, not selected value.

The trigger has a distinct name (Region), selected value (North or South),
required state, and a reference to a current Label (Choose a region).
A local nonmodal blocker covers the trigger when its actual anchored list
opens. The label below the trigger remains current. The covered trigger must
not gain an action or a second focus stop.

## Replay

```sh
scripts/web-anchor-flow27.sh --select-field-meta "$pin27" "$new_evidence"
```

The runner uses the exact existing `web-masked-field-directions` and
`web-font-masked-field-directions` profiles. The direct fixture uses actual
Scene input and FakeShell/OutlineText on the ordinary profile. Both browser
binders share one Wasm. Private compilation stages are reclaimed on exit;
the optional evidence directory retains the site and actual logs.

The original predecessor witness (before the extra independent-state
controls below) used Wasm SHA-256:
`b105a4eb24fe12969fe7efed7519d689e8b1d67aa3d36f29b1a2aff67d883cfc`.

## Observations

The direct Scene witness executed 1/1. A closed ordinary trigger retains its
typed required state, reference and five selected-value UTF-8 bytes. After
the trigger becomes entirely covered, only the separate accepted choice
owner remains: required is false, its description reference is absent, and
the selected-value byte count is zero. The independent description Label
still exists in the same current semantic tree. The covered owner has zero
bounds, no physical control and no activation route. Escape restores the
closed trigger and its original declarations. Selecting an option clears the
requirement and hint, changes the selected value, and returns focus on Escape.

Four actual Chrome environments (ordinary/registered-font host × Canvas
2D/WebGPU) observed the following. All rows below are read from the actual
accepted wire and DOM/Chromium AX snapshots, not guessed from the declarations.

| Stage | Name / role | Required | Hint | Selected value |
|---|---|---|---|---|
| Closed, required | Region / combobox | DOM absent, AX false | None | Wire North; AX value absent |
| Open, covered | Region / combobox | DOM absent, AX false | None | Wire empty; AX value absent |
| Escape | Region / combobox | DOM absent, AX false | None | Wire owner restored; AX value absent |
| Clear while covered | Region / combobox | DOM absent, AX false | None | Wire owner has no value |
| Closed after clear | Region / combobox | DOM absent, AX false | None | AX value absent |

The historical generic non-input mapping places the control's value in
`aria-description` when different from the name. Closed AX descriptions are
therefore North or South, not the declared hint and not a separate AX value.
The covered owner has neither description nor value. The required and
hint assertions distinguish this legacy mapping from the requested metadata.

The actual closed wire uses choice-owner kind 1 and contains North, but
no field-owner metadata. The covered wire uses kind 2 with empty value and
no corresponding real control. Closed and covered DOM have exactly one
combobox: a button while actionable and a non-focusable semantic div while
covered, with a valid relation to the actual list. Keyboard and pointer
opening, option focus, Escape restoration, rejection of covered activation,
state clear/restore, an existing TextEntry with required and a real hint,
ordinary choice and disabled choice controls all passed.

The predecessor demonstrates a composition gap between two existing public
capabilities. The field-owner decoder accepts TextField owners only; the
covered choice producer explicitly retains only its choice relation and name,
and the host does not project independent choice field metadata or a selected
value. A subsequent change should qualify those properties without granting
a covered control, exposing any unaccepted hint, or changing the native
action order. This evidence does not establish native accessibility bridge,
physical assistive technology, or a repaired selected-value mapping.


## Opt-in successor

```sh
scripts/web-anchor-flow27.sh --select-field-meta-candidate "$pin27" "$new_evidence"
```

Use `web-select-field-meta` or `web-font-select-field-meta` for the two
qualified Web binders. The previous profiles and other platform profiles are
unchanged. Use the existing `describe_composite` declaration with
`SelectOnlyComboBox`, independently set `required` and `description`, and
declare a current nonempty Label for the latter. There is no additional
action, role, or focus declaration. Metadata is admitted only for an existing
qualified real or covered select-only choice owner in a nonmodal frame.
A covered owner remains semantic-only. The current label is authoritative;
removing it clears the hint even when the declared reference still exists.

On the successor's direct Scene witness (1/1), required and the current
description survive coverage, an absent Label clears only the description,
restoring the Label restores the description, and clearing the declaration
removes both. The closed trigger still has five selected-value bytes and its
covered owner still has zero. This is shared Scene evidence, not qualification
of any native accessibility bridge or physical assistive technology.

One compiled Wasm, SHA-256
`2eec6ac3366c6f3235992ffc4b399a70fe0d55944db131ad95fd2977869b8594`,
served ordinary and registered-font profiles on both Canvas 2D and WebGPU.
All four actual browser journeys passed. In each, the closed Button and
covered nonfocusable DIV continue to have exactly one combobox projection.
The independent current Label now supplies the accessible description
and `aria-describedby` relation, and required projects to DOM and Chromium AX.
The tests cover removing either property independently, restoration, grouped
copies of the same admitted choice owner, keyboard and pointer opening, option
focus/selection, no covered activation, Escape, and a real modal choice that
retains its existing behavior without this metadata. The existing TextEntry,
ordinary choice, and disabled choice remain controls. In each context the
real decoder refused nine locally malformed wire records and host planning
refused six malformed relations plus two conflicting group copies and a
fabricated modal relation.

| State | Wire field metadata | Chromium AX description | AX value |
|---|---|---|---|
| Closed required and hint | required, hint | Choose a region | absent |
| Closed required only | required, no hint | North (legacy) | absent |
| Closed hint only | not required, hint | Choose a region | absent |
| Covered required and hint | required, hint | Choose a region | absent |
| Covered after clear | absent | absent | absent |
| Closed after clear | absent | South (legacy) | absent |

The actual legacy value channel is preserved, including the closed
`aria-description` fallback and the empty covered selected value.
The successor does **not** introduce a separately accessible selected value,
invalid/status feedback, general validation semantics, or modal support.
This is a scoped part of #332, not the entire field metadata issue.

### Mixed reader behavior

The same optional field-owner plane and record stride are reused, but the
accepted set of records is extended. This is an opt-in compatibility change,
not unrestricted wire compatibility. The exact predecessor host refused the
successor Wasm's select-only field record before exposing controls in all four
browser contexts. The runner retains those host files and checks the refusal.

The successor host also ran the retained predecessor Wasm in all four
contexts: no choice field metadata, original value and legacy description,
original input/focus journey, and the existing TextEntry metadata unchanged.
To replay this direction against retained predecessor evidence:

```sh
node fixtures/select-field-meta27/browser.cjs "$old_evidence/ordinary" --host-override "$new_evidence/ordinary"
node fixtures/select-field-meta27/browser.cjs "$old_evidence/font" --font --host-override "$new_evidence/font"
```

No other platform or previous profile is implicitly upgraded.
