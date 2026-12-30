# Active rows in a keyboard-owned AppKit outline

[Vein #265](https://github.com/pyro-swift/vein-ui/issues/265) asks whether a keyboard user can move an outline cursor while AppKit identifies the realized row. The [earlier hierarchy replay](mac-hierarchy26.md) put keyboard focus directly on each row. This [ordinary Runner fixture](../fixtures/blood26-mac-hierarchy/active/main.blood) also puts it on the list or its containing group. The two children are both named “Same”. They have different keys, and selection can stay on either while the cursor moves.

[Apple’s custom control guide](https://developer.apple.com/library/archive/documentation/Accessibility/Conceptual/AccessibilityMacOSX/ImplementingAccessibilityforCustomControls.html) separates element properties and actions from notifications sent to accessibility clients. [Rune’s table test](https://github.com/anomalyco/rune/blob/5db734e2097127b1c88eba0c9dcf24111fd91edc/crates/rune-kit/tests/a11y/data.rs#L73-L104) keeps focus on a table, checks its active key after Up, then verifies the chosen key on Enter. That test inspects Rune’s semantic tree. Here the [observer](../fixtures/blood26-mac-hierarchy/active/observer.m) inspects an owned Metal view through AppKit.

## Control and decision

| Keyboard owner | Active / selected index | Stock 0.0.26 | Receipts | Hierarchy | Active stage |
|---|---|---|---|---|---|
| Row 41 | 42 / 41 | AXRow 41 | AXRow 41 | AXRow 41 | AXRow 41 |
| List | 42 / 41 | AXList | AXList | AXOutline | AXRow 42 |
| Group around list | 41 / 42 | AXGroup | AXGroup | AXGroup | AXRow 41 |

Stock exposes selection and expansion flags and accepts `View.request_a11y_focus`. Its [Mac accessibility adapter](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/a11y_mac.m#L770-L791) projects the supplied focus ID. The request alone did not change the queried object. Adding the portable `ListBox.active` relation changes the semantic diff, but [the original packer](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/a11y.blood#L1424-L1484) still sends keyboard focus. Hierarchy alone adds disclosure, selected rows and sort metadata.

The [optional patch](../patches/blood-v0.0.26-mac-active.patch) changes only the accessibility focus ID when packing deltas, complete trees and coalesced updates. On a delta with unchanged keyboard focus, it compares the projections of the two sealed trees. The receipt stage already publishes the accepted tree. The Scene’s keyboard focus, command handling, action routing, role flags, selected keys and 64-byte node layout stay intact. No extra focus request is needed.

## What the replay establishes

On macOS 26.5.2 (25F84) arm64 at 2×, the [recorded run](../evidence/blood26-mac-active/measurements.txt) passed the ordinary and traced builds. The trace requires a later accepted Metal drawable before each of 15 queries. Stock has no such receipt evidence. The original seven direct-focus states also passed with the active stage, as did 32 upstream accessibility tests.

- A synthetic Down posted to the owned window reached the wrapper’s binding once. It changed only the active key, moving AX focus from row 41 to 42. The selected object stayed at 42. Sorting moved the same focused object back to 41. A queued pre-sort press produced no reducer action. A fresh AppKit press reached key 3 once.
- Removing key 3 returned focus to the wrapper. Reinsertion exposed a new, enabled object with focus at index 42. The retired element stayed disabled and refused a press. Key 4 had no target until the fixture advanced the realized slice to include index 43. Collapse retired both child targets. Explicitly activating the parent focused row 40. Moving keyboard focus to the sort button kept it there.
- A disabled row and a declared overscan row entirely outside the list both left focus on the wrapper. Blood includes that fourth row in its semantic tree. The projection tests intersection with the list bounds and leaves enumeration unchanged. There are no placeholder objects for unrealized siblings.

**Timing boundary.** In an earlier run a Down posted immediately after switching owners did not reach the reducer. A follow-up focus paint was accepted. The final fixture waits for a sort-only update on the same owner before posting one Down. It never retries an input. This qualifies settled input only. The [receipt gate](mac-hierarchy26.md) still applies during transitions.

## Replay and adoption

On an interactive Apple Silicon Mac with the [verified Blood pin](toolchains.md), run the [serial gate](../scripts/mac-active26.sh) from the repository root.

```sh
scripts/run-mac-onscreen-gates.sh "$pin" --active
shasum -a 256 -c evidence/blood26-mac-active/inputs.sha256
```

Opt in only on a fresh disposable archive with the [hierarchy prerequisites](mac-hierarchy26.md).

```sh
scripts/stage-blood26-portable.sh "$workspace"
scripts/stage-blood26-mac-host.sh "$workspace"
scripts/stage-blood26-mac-hierarchy.sh "$workspace"
scripts/stage-blood26-mac-active.sh "$workspace"
```

Use the existing [list and row declarations](../fixtures/blood26-mac-hierarchy/outline.blood) and supply an explicit `active` ID. Keep a single input handler and key bindings on the list or its immediate semantic group. Only a single direct marked outline can represent a focused group. Direct row focus and focus outside the outline take precedence. The owner remains the native target if the option is missing, disabled, unrelated or entirely outside the list’s own viewport. The projection does not check clipping by an enclosing scroll container. The consumer owns reveal, selection and the choice of the next active key. The stage verifies the [hierarchy output hashes](../patches/blood-v0.0.26-mac-hierarchy.after.sha256) as its preimage. The wrapper lookup scans only the current or previous emitted semantic tree, with no walk of the full model.

**Rollback and removal.** Omit the last stage and rebuild to recover the hierarchy result in the table. The three controls must return 5 for the observed owner focus. Any changed result requires review. On upgrade, replay with upstream metadata equivalents and remove the active patch and its stage when the full query, keyboard, retirement and action sequence passes without them. Preserve the direct-focus control.

**Limits.** The observer checks the focused object and individual focus flags in-process. The existing Mac host compares native focus identity and calls `NSAccessibilityPostNotification` on change. Posting and client delivery were not observed. VoiceOver was disabled. Speech, external AX clients, physical keyboard input, arbitrary wrapper depth, offscreen voice-cursor retention, Windows, Linux and Web remain unqualified.
