# Select-only metadata baseline

This diagnostic composes the existing [field metadata](../field-owners27/README.md)
and [select-only owner](../choice-owners27/README.md) declarations on a real
ordinary trigger. It does not add an engine profile or behavior.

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

Wasm SHA-256:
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

The baseline demonstrates a composition gap between two existing public
capabilities. The field-owner decoder accepts TextField owners only; the
covered choice producer explicitly retains only its choice relation and name,
and the host does not project independent choice field metadata or a selected
value. A subsequent change should qualify those properties without granting
a covered control, exposing any unaccepted hint, or changing the native
action order. This evidence does not establish native accessibility bridge,
physical assistive technology, or a repaired selected-value mapping.
