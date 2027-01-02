# Passive separator (#466)

The optional successor
`web-font-radio-group-wrapped-runs-passive-leaves-field-presentation-disabled-progress-separator`
adds explicit named passive separators:

```blood
v.rect("rule", ui.Box{w:.Fixed(100.0),h:.Fixed(2.0),style})
v.describe_label("Section boundary")
v.describe_separator(.Horizontal)
```

`.Vertical` is the other orientation. The declaration supplies orientation;
paint geometry never does. A decorative or unnamed rule is not a
separator. Simple rectangular rules and other named passive Group leaves
reuse the same accepted visibility, disabled state, identity and order
used by passive progress. The mark grants no click, focus, input,
adjustment or Tab target. Duplicate separator marks and conflicting
progress/range/action/role declarations do not acquire separator state.

Only the optional passive-leaf plane extends its existing V1 discriminant:
tag 3 is horizontal, tag 4 is vertical. Both variants carry the ordinary
name, real parent, bounds, flags and control ordinal. Both require empty
value text and zero set fields; orientation uses the tag itself, not
unrelated fields. The reader accepts tag 4 only in the passive-leaf plane
(the previous restrictions on other planes remain unchanged). The legacy
zero tag and progress tags 1/2 retain their interpretations. No record or
header shape, native A11yNode interpretation, desktop role ordinal or
previous profile lock changes.

The existing passive span is mirrored as a named separator with the
explicit aria-orientation. It remains nonfocusable and nonadjustable.
The same keyed span clears prior progress value attributes when changing
to a separator, and clears orientation when returning to progress.
Unadmitted, hidden or covered content disappears through the existing
semantic reconciliation rather than a separate DOM path.

## Replay

The matched variants reuse the [progress fixture](../passive-progress27/README.md)
and its browser driver. A common fixture patch supplies identical visual
geometry, keys, phase order, ordinary controls, and existing progress
declarations to both profiles. The final candidate patch adds only the
new separator declarations and corresponding accepted semantic assertions.

```sh
scripts/web-blood27.sh "$pin27" --passive-separator
node fixtures/passive-range27/browser.cjs "$out" --separator
```

| Phase | Divider paint | Divider declaration on successor |
| --- | --- | --- |
| 0 | vertical | horizontal separator |
| 1 | horizontal | vertical separator, same key |
| 2 | vertical, reordered | progress 30/100, same key |
| 3 | vertical | horizontal separator, same key |
| 4 | hidden | horizontal separator, hidden |
| 5 | covered | full geometric modal excludes base |
| 6 | vertical | vertical separator, disabled/restored |
| 7 | ordinary button | real focusable control with the same key |
| 8 | vertical | horizontal separator, activated focused button retired |

The predecessor only names the divider, except for the same real progress
declaration in phase 2 and real button in phase 7. A separate 60→75→indeterminate→hidden→disabled
progress witness and independently adjustable slider retain their earlier
semantics. Decoration, unnamed leaves, duplicate/conflicting declaration
negatives and the actual Tab order distinguish semantics from visibility
or physical routes. Activating the actual focused button replaces its
key with a passive leaf; it must lose the old focus, DOM control and Tab
stop without losing the surrounding ordinary controls. Browser wire controls use real output from the
copy-passive-leaf export, testing unknown tag, foreign role, illegal
payload and short transfer, plus both old/new reader pairings.

The native Scene retains typed separator orientation in the accepted
semantic node but its unchanged desktop ABI still reports a named Group.
The intended specialized separator role is opt-in Web only; this is
not a native AX/UIA/AT-SPI or Android implementation.

## Observed

On the pinned .27 compiler, macOS arm64 and local Chromium:

- Pristine controls passed 49/49. Native Scene and ABI checks passed.
  The nine native phases include direct accepted-key Focus and Activate
  attempts on passive/hidden/covered divider IDs, and activation of
  the actual focused button followed by accepted focus retirement.
- Both matched sites passed all nine phases on Canvas 2D and WebGPU
  (36 observations). Actual accessibility orientation follows the
  explicit declaration opposite the painted geometry. Horizontal,
  vertical, progress and horizontal again retain the same passive DOM
  object while clearing stale orientation/value attributes. Hide and
  modal remove the separator, restoration carries disabled state.
  The focused button is retired on replacement. The two surrounding
  controls, independent progress and real slider routes retain their
  expected behavior and Tab order.
- Both old-reader/new-record pairings refused the new tag, and both
  new-reader/old-record nine-phase journeys passed. Eight corrupt
  transfers refused illegal payload, unknown tag, short copy and
  foreign role without publishing the new separator.
- The first browser run failed a stricter assertion that a separator's
  AX `settable` property must be absent. The Chrome-native comparator
  explains that observation: a noninteractive HTML `hr` and an
  unfocusable ARIA separator both report `settable:true`, yet neither
  exposes numerical value/bounds or receives Tab focus. An explicitly
  focusable separator with an ARIA value exposes the range and receives
  real Tab focus. The actual passive fixture matches the native
  reference: no AX focusable/value/min/max, no tabindex or numerical
  DOM attributes, programmatic focus refused, actual Tab bypasses it,
  and no admitted native control/action route. We preserve the raw
  settable observation rather than claim it is false or treat it as
  evidence of an actual adjustable action. CDP does not certify every
  platform assistive-technology action.

Wasm digests of the verified sites:

- predecessor: `ae0dcb3634f33a9f5dc6c84777c35687aa1420c2520f3a55523e7315296e7e61`
- candidate: `4cfffd614d1ba88233e1e2934d0f7f2be8ecbf4b76d64f41063c97092ad3a333`

Both retain the two existing font-measurement imports; all 263 prior
profile locks and 100 prior patch locks remain unchanged. The final
focus/action and native-reference fixture checks were rerun against
the identical staged source and verified Wasm sites, without another
Wasm build. Native platform separator roles, physical assistive
technology actions and partial-modal or arbitrary clipped/overlay
structures remain unqualified.
