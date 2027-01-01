# Wholly clipped ordinary action traversal

The existing action-reveal profiles expose a partially clipped button on
keyboard focus, but ordinary buttons wholly below the viewport are still
excluded. The direct row witness starts with four rows and a partly visible
Append. Tab reveals it, Enter adds the fifth row and focuses its editor, and
Tab reaches Remove. The next Append is now wholly clipped. On the unchanged
Mac predecessor, PageDown from Remove leaves the scroll offset at 54 points;
Tab moves away from Append instead of revealing it (the required offset is
92 points).

The optional successor applies only to ordinary primary-action buttons in a
live Scroll subtree. An admitted but wholly clipped action contributes a
focus-only nomination in the same declaration-order Tab sequence. It is not
an initial or wrapping stop, a pointer hit, a hidden DOM control, or a general
programmatic focus grant. It is eligible only after an already focused owner
and exact displayed membership. Shared scroll geometry must be feasible again
before focus transfers. Disabled, covered, transformed, composite and
unsupported geometries retain their existing exclusion. An intervening manual
scroll cancels the hidden-action request, including a submitted nomination not
yet accepted. A dropped or retired presentation cannot activate the action.

The existing Web PageDown path from a focused ordinary button still scrolls:
this is useful for explicit navigation, but does not cover an editable-field
source where PageDown remains editor-owned and the surface itself is not a
sequential Tab stop. The existing non-wrapping Web Tab handoff consumes a
confirmed nomination on the opt-in successor; no host-specific traversal or
new Web bridge is introduced.

- `scripts/hidden-action-reveal27.sh <pin> --parent`: unchanged native
  predecessor, strict row test expected to be red at the wholly clipped
  action; the partially clipped Append and fifth-row focus must already work.
- `scripts/hidden-action-reveal27.sh <pin>`: opt-in native successor, actual
  offscreen Metal row flow and logical receipt/guard controls. Retains the
  unchanged partial-action and applicable field reveal regressions. The old
  field guard which explicitly requires an enabled hidden ordinary action to
  be absent remains a predecessor-specific gate, not a requirement of the
  successor.
- `scripts/hidden-action-reveal27.sh <pin> --nested`: independent
  two-scroll ancestor witness on
  `mac-field-focus-roles-input-anchor-flow-action-reveal-groups-hidden-action-reveal`.
  Measures both scroll offsets and two visible marker positions, verifies
  the initially absent owner/hit, accepted semantic geometry, Metal pixel,
  keyboard and pointer activation, and navigation to a sibling control
  outside both scrolls. Oversized and disabled wholly hidden actions must
  be skipped without movement or activation. On arm64 Mac (offscreen Metal,
  UI digest `e59edd7d65b206788a0fe6b6ddcc4b28a3b29f5c8b17f1887c5effb61babb78b`),
  both tests passed: the logical offscreen Button starts at 352–384 points
  with no confirmed hit and the inner marker still owning packed focus; the
  accepted action lies at 236–268 after inner 54 and outer 62 point offsets.
  Both refused cases retain zero offsets. Native logical accessibility
  intentionally keeps offscreen scroll descendants; this is not a visible
  control, a confirmed pointer route or physical accessibility-client proof.
- `scripts/web-full-reveal27.sh <pin> --hidden-actions`: one measured Wasm
  for ordinary and registered-font Web successors. Real keyboard row
  addition, field-only reveal, reverse/exit, disabled target, screenshot
  pixels, manual scroll and rejected paint controls under Canvas2D/WebGPU.
  The refusal oracle observes the old accepted projection at the thrown
  paint. Persistent refusal must leave the accepted counter and proxies
  unchanged while Tab exits without activation. A single refusal may be
  followed by a genuinely successful focus-out repaint; its new accepted
  counter and pixels, not the still-visible error text, authorize the new
  visible proxy. This is not a general failed-presentation recovery contract.

Earlier profiles are immutable, including the existing action-reveal
hidden-button exclusion. This witness is offscreen/native logical and browser
evidence, not physical input, native accessibility-client, Windows or Linux
runtime qualification.

## Content-composed press (#423)

A neutral six-record fixture uses the same field/Remove layout with either
`button_box` or a labeled row containing explicitly decorative leaf content
and a single `on_click`. After scrolling to the bottom, reverse traversal from
the second editor must select the first removal action even when its proxy was
absent. The unchanged predecessor qualified the leaf and no-wheel controls but
skipped the hidden composed action in native offscreen Metal and in every
ordinary/registered-font Canvas 2D/WebGPU pairing. The corresponding successor
adds no new hit, key owner, or bridge. It limits admission to a labeled primary
row with only decorative leaf children, no child or ancestor action/handler,
and no conflicting semantic marks or owned shortcut.

Run `scripts/hidden-action-reveal27.sh <pin> --composed` for the twelve native
cases (including existing ordinary/nested controls and rejected or retired
receipts) on the cumulative 0.0.27 profile.
Run `scripts/web-modal-authority27.sh <pin> <new-evidence> composed` for the
twelve paired composed-action/leaf controls and twenty-eight existing hidden
action, nested, and presentation-rejection journeys on one exact measured Wasm.

Observed: native 12/12 and Chrome 159 40/40 on Apple silicon. The hidden proxy
was absent before reverse navigation in all four host/backend pairings; the
newly visible action received the accepted focus and removed the correct first
record. This evidence covers no physical input, OS accessibility client,
Windows or Linux runtime.
