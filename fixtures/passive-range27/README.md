# Passive ranges and separators (#466)

The public Blood 0.0.27 declarations supply neither a distinct passive
progress role nor a separator role with explicit orientation. These are
independent gaps. A read-only range is not necessarily progress.

The witness uses two ordinary buttons and a range declared with
`describe_range(current, 0, 100)` and `describe_label` on a painted
rectangle. A second rectangle carries only a label. An unlabeled range
and a decorated rule (also given a label before decoration) guard against
accidental promotion. The fixture advances through:

| Phase | Range | Divider |
| --- | --- | --- |
| 0 | 60 | Horizontal |
| 1 | 75, same key | Vertical, same key |
| 2 | Opacity hidden | Opacity hidden |
| 3 | No numeric mark (indeterminate attempt), reordered | Horizontal, reordered |
| 4 | 75, disabled | Horizontal |
| 5 | Full geometric overlay covers base | Covered |
| 6 | 75, restored | Horizontal, restored |

An ordinary static note is a positive control for the passive-leaf profile.
Phase 6 also adds a genuine actionable canvas slider, with its own existing
focus target and Up command; it is not a proposed passive implementation.
The ordinary container path uses rows/columns; only the full geometric
overlay phase uses a stack.

## Replay

From the repository root, supply the [pinned toolchain](../../docs/blood27.md),
local Chromium, Node and Playwright Core.

```sh
scripts/web-blood27.sh "$pin27" --passive-range
node fixtures/passive-range27/browser.cjs "$out"
```

Set CHROME, PLAYWRIGHT_MODULE, WASM_CLANG and WASM_LD as needed.
Use the printed evidence directory for `$out`. The runner stages the exact
stock archive plus the opt-in profile
`web-font-radio-group-wrapped-runs-passive-leaves-field-presentation-disabled`.
The stock page retains its automatic startup; the opt-in host starts through
its public entry point. The observer reads the actual accepted Scene after
a real Web Surface step and does not supply semantic records or mutate the
application. The browser checks Chromium's full accessibility tree, actual
Tab focus and normal button identity through the first five phases. The
slider comparison deliberately expects the older stock mirror not to add
the newer adjustable route.

## Observed

On macOS arm64 with the pinned .27 compiler and local Chromium:

- Pristine controls passed 49/49. The stock native Scene test passed all
  seven phases using FakeShell and OutlineText, including actual focus
  transitions, the full-cover overlay, and the real adjustable key command.
- Both Canvas 2D and WebGPU passed the stock and current profile journeys
  (28 accepted phase observations). Neither mirror published the passive
  range or named divider. Both omitted the decorative rule. The current
  mirror published the ordinary note as StaticText in non-modal phases;
  both exposed only the overlay button while covered.
- In the accepted Scene, a visible passive range and named divider are
  named Group nodes with no value bytes, with their declared disabled
  state and visible bounds. The anonymous range is an unnamed Group.
  A changed 60-to-75 declaration has no corresponding numeric field in
  this semantic node. Changing the divider geometry provides no semantic
  orientation. The indeterminate attempt has no number, but also no
  progress role. All these passive rectangles lack control membership.
  Hidden, decorative and covered nodes are absent.
- The two normal buttons have stable DOM identities and Tab order before
  the modal. Only the actual adjustable slider adds a focus target. On
  stock Web it remains a Button, and Up does not dispatch its key command.
  On the current profile it is a slider with real accessible min=0,
  max=100, current=60, focusable/settable, and Up advances the model and
  accessible current to 61.

Wasm digests for the observed sites:

- stock: `20e782ba820c17cae0847e555f250030dff38e336f8a5280cb04e9b5e870bbbc`
- current: `93e2b6adede2624633e687693e84a2f9be594b6ed23e57e9ef9abdbccdb78f35`

The final current site was recompiled with the existing semantic-owner
export wrappers after the paired build; the underlying staged UI and
fixture source were identical. A full replay uses those wrappers from
the outset. This is native Scene and Chromium AX evidence, not physical
screen-reader speech, platform AX/UIA/AT-SPI certification or Android
runtime evidence. The overlay here is a full geometric blocker, not a
separate partial-modal or occluded-sibling qualification.

## Decision

Stock `pkg/ui/view.blood` implements `describe_range` (line 3389)
as the RANGE, RANGE_ADJ or SLIDER mark with three f32 bit fields.
`pkg/ui/a11y.blood` (Role, Sem and the semantic walk around line 1113)
has no passive range role, orientation or structured bounds/value
fields; the mark or an explicit label can cause a Group to be emitted.
The stock desktop bridge maps Group to Group/panel, not a progress
indicator or separator. Android separately reads the range mark
(`pkg/ui/android/access.blood` and `BloodAccessibility.java`); its
RangeInfo path does not establish a shared explicit progress/metric
distinction. The opt-in Web ordinary group path projects actual control
membership; it does not provide an independent named leaf. The
`web-passive-leaves` profile selects the accepted Label/Image roles,
and `web-range-sliders` requires explicit slider markup plus an
existing admitted actionable control.

The smallest reusable next contract is an explicit *passive* declaration
for progress (determinate finite bounded numeric state or an explicit
indeterminate state) and a separate explicit separator declaration
(horizontal or vertical). Keep the existing generic range, meter-like
uses and adjustable slider unchanged. Do not infer role from range
metadata, label text or painted geometry. Reuse accepted semantic
visibility, names, identity, source order, decoration and modal admission.
Transport only the passive role's necessary fields on the matching
opt-in host/engine contract; do not create hits, tab targets, synthetic
controls or a second paint path. A future native bridge must map the
roles explicitly rather than relabeling a generic Group. Test the
progress and separator lanes independently against this fixture before
claiming either capability.
