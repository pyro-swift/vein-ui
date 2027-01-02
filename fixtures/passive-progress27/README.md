# Passive progress (#466)

Progress is explicit and separate from the general range and slider
declarations. The optional successor
`web-font-radio-group-wrapped-runs-passive-leaves-field-presentation-disabled-progress`
adds two declarations:

```blood
v.rect("progress", ui.Box{w:.Fixed(60.0),h:.Fixed(12.0),style})
v.describe_label("Progress")
v.describe_progress(60.0,0.0,100.0)
```

For indeterminate progress, replace the final call with
`v.describe_progress_indeterminate()`. A determinate declaration requires
finite current/min/max, min strictly below max, and current within the
closed bounds. The named passive leaf uses the same accepted semantic walk,
visibility, disabled flag, real parent, and source-order admission as ordinary
passive leaves. It never grants a control, hit, keyboard focus or adjustable
action. Duplicate or incompatible marks (including generic ranges, sliders,
interactive nodes and custom value text) cannot promote a node to progress.
The ordinary scalar range and divider remain unchanged. Explicit decoration,
hidden bounds and modal isolation are inherited from the same projection.

This profile retains an explicit typed progress state in the accepted
semantic node and its conventional numeric value text when determinate.
No existing desktop host role numbers or native ABI record interpretation
change; a desktop bridge still sees a named Group. The actual specialized
role below is qualified for the optional Web profile, not yet a native AX,
UIA, AT-SPI or Android contract.

## Passive progress V1 wire variant

Only in the optional passive-leaf plane (64-byte records), the previously
zero tag becomes a versioned discriminant. Existing ordinary Leaf records
remain unchanged. The new variant carries the existing Group role, real
semantic parent, accessible name, visibility bounds, flags, and control
ordinal. All are validated using the ordinary passive-leaf path.

| Offset | Ordinary record | Progress V1 |
| --- | --- | --- |
| 40/44 | empty value slice | shortest f32 current text for determinate; empty for indeterminate |
| 48/52 | zero set fields | exact f32 min/max bit patterns for determinate; zero for indeterminate |
| 58 | zero tag | 1 (determinate V1) or 2 (indeterminate V1) |
| 60 | control ordinal | same control ordinal |

These aliases have meaning only within the new explicitly tagged passive
record, never for native A11yNode, actual controls or list membership. The
new reader decodes the variant into named progress state, without exposing
the payload as a set position. An unknown tag, wrong role, inconsistent
value, invalid bounds, short transfer or collision with actual admitted
owners is refused before paint or reconciliation. Older readers reject a
new tagged record; newer readers can continue to mirror an old surface
carrying only ordinary records. ABI version 3, header size and layout,
plane count, record stride and existing profile locks are unchanged.

The existing passive DOM span is reconciled as an accessible
`progressbar` rather than a new hit proxy. It has the accepted label,
determinate bounds/current or no numerical value attributes when
indeterminate, and the accepted disabled state. Role changes clear
previous progress attributes. It does not gain tabindex, adjustability,
a second painter or a separate source of semantic truth.

## Replay

Reuse the original [passive range witness](../passive-range27/README.md)
and its browser driver. The two small fixture patches provide matched
geometry, phase order and ordinary/adjustable controls; the predecessor
uses only the legacy range declarations while the successor uses the
new public declarations. Both are compiled through the real Surface entry.
The unmodified stock/passive-range replay remains available separately.

```sh
scripts/web-blood27.sh "$pin27" --passive-progress
node fixtures/passive-range27/browser.cjs "$out" --progress
```

The fixed phases are 60/100, changed 75 with signed fractional bounds,
same-key indeterminate (reordered), opacity-hidden, disabled/restored,
full-cover overlay and restored fractional current. The genuine adjustable
slider remains independently named and actionable. The candidate's invalid,
duplicate and generic-range-conflicting progress declarations, the
decorative rule, anonymous range, and labeled divider must not acquire
progress semantics. The positive browser checks require the actual AX
role, bounds, current, disabled state, no adjustable action or focus,
stable in-place update, cleared value on indeterminate, and preserved
ordinary Tab targets. Compatibility and corruption controls use the real
Wasm transfer and paired reader assets.

## Observed

On the pinned .27 compiler, macOS arm64 and local Chromium:

- 49/49 pristine controls; accepted native Scene 1/1 (seven phases with
  FakeShell/OutlineText); ABI checker passed.
- Both profile sites passed the full Canvas 2D and WebGPU journeys
  (28 matched phase observations). The predecessor has no progress role.
  The candidate exposes one progressbar with the exact 60, 75, and
  75.125 currents and signed fractional bounds. The same DOM object
  survives the value update and switch to indeterminate; its AX current
  and DOM value attributes are absent in that phase. Hide and full-cover
  overlay remove it; the disabled state is exposed on restoration.
  Both ordinary Tab targets retain their identity before the modal.
  The real adjustable slider remains distinguishable and its Up
  command advances from 60 to 61.
- Both old-reader/new-record journeys refused the unknown passive
  binding. Both new-reader/old-record journeys passed all seven phases.
  Eight corrupt-transfer checks refused bad bounds, an unknown tag,
  a short copy, and a foreign role without publishing the new value.
  The prior stock/passive-range driver's original 4/4 observations
  matched byte-for-byte, using previously verified artifacts.
- The two Wasm digests were
  `0c224ffd956d0d602850884bdd5e556bbba3f8cbd8c84f20250e5e2207fc483e`
  (predecessor) and
  `bd450326b21cab8f470aeb8ec714cde3271cd8f765a13db4cec66dc42d6557a7`
  (candidate). Both retain the existing two font-measurement imports.
  All earlier locked profiles and patches were unchanged.

This does not certify physical screen-reader behavior, native platform
progress roles, arbitrary clipped/overlay structures, or partial-modal
scope. The explicit separator contract is still independent and unresolved.
