# Disabled field presentation (#463)

The optional Web field presentation path in #461 coupled its presentation
record to an enabled input target. Accessibility projection deliberately
retains disabled fields without granting an input route; the record was
missing, causing the reader to reject the entire frame.

The new leaf
`web-font-radio-group-wrapped-runs-passive-leaves-field-presentation-disabled`
keeps ABI 3 and all prior profiles unchanged. For a disabled semantic field,
the collector checks the hit's exact mounted node and identity, then matches
its owner to the currently unavailable registry right. Only the owner
identity and generation are used for presentation. No pick or input right
is created. The enabled path still requires the existing projected target.
Missing or mismatched ownership remains a rejected frame. No host or ABI
validation changes. Roll back by selecting the previous profile.

## Replay

Use the pinned .27 compiler/source and Chromium as in the
[#461 fixture](../web-field-presentation27/README.md). Set `out` to the
printed directory.

```sh
scripts/web-blood27.sh "$pin27" --disabled-field-presentation
node fixtures/web-disabled-field-presentation27/browser.cjs "$out"
node fixtures/web-field-presentation27/validator.cjs "$out"
```

## Observed result

Chrome 159.0.8154.113 macOS arm64. With identical public declarations and
registered font artifacts, the preceding leaf rejects all eight disabled
specimens on both Canvas 2D and WebGPU. The candidate passes all fourteen
specimens on both backends (56 paired observations).

| Case | Previous controls / field records | Candidate |
| --- | --- | --- |
| Two ordinary fields | 2 / 2 | 2 / 2 |
| Disabled field, mixed | 3 / 2 | 3 / 3 |
| Read-only alone | 3 / 3 | 3 / 3 |
| Unrelated disabled button | 3 / 2 | 3 / 2 |
| Inherited disablement | 3 / 2 | 3 / 3 |
| Disabled field, isolated | 1 / 0 | 1 / 1 |
| Empty read-only disabled, mixed | 3 / 2 | 3 / 3 |
| Empty read-only disabled, isolated | 1 / 0 | 1 / 1 |

The corrected inputs are named textboxes, with the declared 14 pt
registered face, 10 × 4 pt content inset and 240 × 32 outer rectangle.
Disabled fields retain empty values and flags, refuse actual DOM focus,
and reject binder focus/edit. Both ordinary neighboring fields remain
available, and the first accepts edits even with the disabled read-only
field present.

Direct and inherited disable/enable/disable transitions keep the same
DOM node and owner generation, accept an edit when genuinely enabled,
and preserve the value and refuse edits when disabled again. A read-only
field remains noneditable even after enablement. All six transition
journeys passed. Actual unavailable owner tests reject wrong hit node,
wrong ID, missing registry right and a mismatched owner generation.
An enabled owner is not an unavailable presentation owner. Stale
serial and short presentation transfer are refused by the unchanged
reader, and the next valid frame recovers. The #461 decoder regressions
also pass (2 positives, 14 negatives); pristine controls 49/49 and
repository invariants 7/7. The host JS, shader, font and page are byte-identical across the two builds.

The zero-height specimen remains unprojected. The spacer specimen
was admitted by the layout and is not evidence of partial clipping.
No general clipping, transforms, multiline editor, IME, physical OS
input/AT, native baseline or broader font qualification is inferred.
No default profile or application deployment is changed.
