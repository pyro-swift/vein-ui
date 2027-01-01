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
