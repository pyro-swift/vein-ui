# Ordinary text overflow and passive action groups

This is an independent boundary witness for [#329](https://github.com/pyro-swift/vein-ui/issues/329) (constrained text) and [#417](https://github.com/pyro-swift/vein-ui/issues/417) (named ordinary action groups), not an implementation of either capability.

The same declaration has a Hug name, Fill one-line `View.text_box`, and Hug plain action in an actual Row. Resize the live window in both directions. A second constrained ordinary button is a comparison control. The named passive action Row contains a nested select-only trigger and an independent ordinary action. A separate named group contains a genuinely selectable button.

## Reproduce

```sh
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" scripts/web-anchor-flow27.sh --text-group "$pin" "$new_evidence_directory"
```

Blood 0.0.27, Mac arm64, Chromium. The runner uses the existing measured preview binder, immutable host files, same two text imports and one Wasm for the two exact host profiles. Native direct uses the existing scoped Metal window and accepted logical Scene. No native operating-system accessibility bridge or native ellipsis paint is asserted.

| Profile | UI digest |
|---|---|
| `mac-field-focus-roles-input-anchor-flow-action-reveal-groups` | `42b79cc2a67f2f8d32a4951d98b3578117b8684a985765cb6a055e1a664559d4` |
| `web-common-roles-groups-anchor-flow-action-reveal` | `cd3fc3578afe8a365104c4b826f41a25a87d458c88aa380945de6cc91bf13d45` |
| `web-font-common-roles-groups-anchor-flow-action-reveal` | `6bce6ef59da5053127f23b5472e36f9085349668bde1fc06e9759fa37fc7fbb8` |

One linked Wasm SHA-256: `bb4a8edd1fe1508b94b49cfac8169a8cd2b14ced5bd69cfaed217edb887894ea`.

## Observed boundaries

Eight actual Chromium journeys (both backends, ordinary and registered font, initial widths 358 and 700 CSS px; every journey resizes and restores) reproduce both gaps:

| Text face | Complete draw string advance | Narrow clip | Wide clip | Constrained button advance / clip |
|---|---:|---:|---:|---:|
| Ordinary | 463.415 | 237.824 | 579.824 | 194.929 / 84 |
| Registered | 436.686 | 239.937 | 581.937 | 186.162 / 84 |

The accepted frame supplies the full ordinary text run at the real allocated width. The actual renderer calls `fillText` with the complete string and clips to that width. It does not emit end ellipsis. The wide run fits; the narrow run is clipped. Both backends do the same. The ordinary button comparison also clips; this observation is not a statement about the renderer-specific native button ellipsis gate. Sibling action allocation restores exactly, independent of text clipping. No change is needed to its layout.

The ordinary named action Group is absent from Chromium AX. Both its actual controls remain correctly admitted, and the plain action is not selectable. The independent selectable Group has the correct child association. Disabling the plain action does not create authority or a hit. A nonmodal cover removes the base groups and ordinary action from AX while preserving the genuine covered combobox and list relationship; Escape, Tab handoff, pointer pick and real ordinary activation succeed when applicable. The native test passes 1/1 at both widths, observing the Group role in the named declaration, actual action controls, stable text allocation, covered owner, dismissal and disabled/reenabled action.

The observer reports the two missing capabilities explicitly. A successful reproduction means the existing failure was observed and the independent controls passed, not that either missing feature has been fixed.

## Smallest supported extensions

- End ellipsis for a declared ordinary one-line text node, using the final allocated width and the actual text metrics, with unchanged full underlying text and defaults. The existing clipping behavior remains appropriate when no ellipsis is declared. The lower-level rich-text overflow enum alone is not a declarative width-aware View API.
- Named passive Group projection for genuine admitted ordinary action descendants, including nested select-only controls. Use accepted semantics and known relation ownership; never manufacture selectable state, a hit, a new focus stop, or a group behind an occluding cover. Existing selectable group behavior remains a positive control.

These are independent typography and semantic-admission requirements; neither depends on the other.

## Ordinary group opt-in

Use `--ordinary-groups` to qualify the new ordinary-group profiles rather
than reproduce the earlier projection gap. `--ordinary-groups-web`
runs the same Web and scoped logical checks without rebuilding the native
window witness.

The new ordinary and registered-font profiles append
`-ordinary-groups` to their declared-text-ellipsis parents. Their UI
digests are respectively
`00e986cc94a0ce2e836c115ce754aee9e23894717f1d8fba3d87ec8804af7ec0`
and `5e57617731b656ff7e9013734089ca6a7d4a2bf15a1a6fcabf27c680cf055a7a`.
All 172 earlier profiles are unchanged. Both new binders use a single linked
Wasm (`0d5c6cdf6ebdc7be873ea5d6182bc41b5801c313f4ab18d18638e50605fe3619`).

An admitted ordinary button, including a select-only trigger, may belong
to one named passive Group through unnamed passive structural ancestors.
The bounded accepted-tree walk excludes intervening named groups,
interactive or composite owners, stale/cyclic ancestry and conflicting
layer membership. Neither group labels nor ownership records create
controls, selection, hits or focus stops. The explicit membership record
uses the existing group plane; pair the new Wasm with its qualified
binder. The preceding actual binder refuses the unfamiliar membership
record before dispatching actions.

Eight actual Chromium journeys pass, with genuine AX membership and
member order, disabled and covered-state checks, same-length group-name
updates, pointer activation, Tab and Escape. Each journey rejects seven
malformed membership packets, preserves the preceding group-plan shape,
and confirms default text clipping remains unchanged. The scoped native
logical checks pass 3/3 (including mixed-layer and structural bound
controls); the mixed-layer parent control passes 1/1 and the pristine
suite passes 49/49. This is not native operating-system accessibility
qualification and does not require enabling text ellipsis.

For a short lifecycle replay against that retained evidence directory
(no compiler or replacement host):

```sh
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" node fixtures/web-text-group27/browser.cjs "$evidence_directory" --ordinary-groups-lifecycle
```

All four ordinary/registered-font and Canvas 2D/WebGPU contexts pass
at 358 CSS px. Opening the real nonmodal popup removes the prior
ordinary Group DOM node and its AX group in the same live document.
Escape recreates the exact ordered membership with the same logical
ID. After a real name/state change, the public stop function removes
the accepted controls and group. A new start in the same document
publishes the initial state and one newly scoped Group; one real
Confirm click increments the counter exactly once. This specifically
tests live occlusion/removal and restoration, not an arbitrary
declaration edit or a synthesized frame.
