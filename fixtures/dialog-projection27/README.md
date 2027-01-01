# Accepted dialog modality on Web (Blood 0.0.27)

The same actual dialog declaration has two independent meanings:

- `Style{overlay:true,blocks_input:true}` determines geometric pointer coverage.
- `View.place_anchor(..., .Some(OverlayPolicy{modal: ...}))` places an explicit
  modal policy on an accepted overlay scope.

The latter API is part of the opt-in Vein profile, not the pristine Blood
0.0.27 release. `describe_dialog`, `describe_label`, and the expanded state bit
are stock semantics.

A visible dialog under an explicitly non-modal anchored scope must not
silence unrelated base controls merely because its panel blocks input within
its bounds. An actual blocker opts out of modal inference only if its own declared
anchor and exact ID match one unique, current confirmed non-modal scope.
Unspecified and independently modal blockers retain the established geometric
inference, including nested legacy dialogs. This does not change hit admission
or the shared focus order.

## Replay

```sh
PLAYWRIGHT_MODULE=/path/to/playwright-core CHROME=/path/to/chromium \
  scripts/dialog-policy27.sh "$pin27"
```

The script stages the scoped native profile and both exact Web successors,
runs direct native and actual Chromium tests, shares a measured Wasm only
after checking package identities, and reclaims its private build stages on
exit. To run the strict policy checks against the preceding Web profiles, add
`--baseline`; those checks are expected to exit nonzero on the explicit
non-modal counterexample. A compile refusal is not evidence of that failure.

| Profile | UI SHA256 |
|---|---|
| `web-common-roles-groups-dialog-policy` | `cf3507305c7b79fb977b4751a2dfca51097c53a36fe9d605215c1b1f49df4c7a` |
| `web-font-common-roles-groups-dialog-policy` | `718bfea086f541f4b041837ca9a42e8788a5880d28c4a1e7505db0e56c177481` |

Both extend the corresponding exact grouped Web predecessor with
`web-dialog-policy` (SHA256
`26635211431b8f6cdc8747bdd87f458d054a2a1079885d69dfdbdd0960e123e2`).
The patch affects only the Web Surface's modal summary; no previous profile
or patch digest, frame ABI, DOM implementation or native host changed.

## Observed boundary

On the preceding revealed ordinary Web profile, four actual open/close
journeys in both Canvas 2D and WebGPU showed the same modal wrapper for
explicit non-modal, explicit modal and unset policies. The base was inert
and hidden to Chromium AX even when the actual anchor and dialog did not
overlap the trigger. Native direct Scene tests independently retained the
declared dialog name, trigger authority, explicit accepted policy, and
panel's independent action.

The two candidate postimages were verified on Chrome 159.0.8154.113, with
ordinary/system and registered Figtree binders using the same measured Wasm:

- Native direct tests 2/2, covering eight policy and nested-route cases.
- Browser 32/32, covering four single-dialog variants and four nested
  policy combinations in both backends and both binders. On the
  non-modal panel, the actual trigger and another base control remain
  in AX; Shift+Tab reaches the base and Tab returns to the panel. Explicit
  modal and unset legacy cases retain existing AX and keyboard confinement.
  Nested explicit and unspecified scopes keep their independent policy when
  opened and retired;
  real editing of the focused nested textbox commits `q` and close restores
  its owner. Clicking the separate actionable panel is not another trigger.
- An additional ordinary Canvas 2D control rejects actual modal opening at
  paint. The preceding accepted DOM remains non-modal and does not expose
  the rejected dialog or its controls.

This qualifies only explicit non-modal opt-out and preservation of the
existing modal inference. It is not a full dialog accessibility bridge: the preceding modal wrapper still uses
its generic name, and a passive non-modal dialog is not yet conveyed as an
independent named AX container. An ordinary button's expanded bit only
expresses the open state; a durable closed/open popup relationship is not
established by it. No generic trigger association is inferred from a click,
a label, or an anchor alone. Physical screen readers and non-Chromium hosts
are outside this replay.


## Separate modal authority counterexample ([#402](https://github.com/pyro-swift/vein-ui/issues/402))

Run the strict negative independently:

```sh
PLAYWRIGHT_MODULE=/path/to/playwright-core CHROME=/path/to/chromium \
  scripts/dialog-policy27.sh --authority-negative "$pin27"
```

Neither mode below is included in the policy gate's successful journey count.
In mode 1, an explicit modal dialog occupies only part of the surface. The
base is inert in DOM and absent in AX. Yet a real pointer press/release at
the nonoverlapping base trigger's coordinates (56, 37) reaches the engine
and closes the dialog. This was observed on both the preceding released
Web profile and the exact candidate; the negative exits 1.

Mode 7 has an explicit modal scope with `blocks_input:false`. Its base is
not inert, and the same real pointer action also closes it, another strict
red. The conservative policy patch intentionally leaves this previously
unqualified modal behavior unchanged; it does not turn a policy-only modal
into a new keyboard/AX trap without matching engine pointer authority.
The geometry blocker and accepted overlay dismissal policy do not yet
share a complete modal input barrier. Do not treat either mode as an
enabled modal capability.
