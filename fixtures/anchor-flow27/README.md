# Anchored overlay exclusion from normal flow (Blood .27, #315, #337)

An anchored overlay usually should not change the geometry of the
interactive control that opened it or adjacent ordinary children. But
some existing callers deliberately include an overlay's extent in
normal layout. The explicit new operation is therefore opt-in on
`View.place_anchor`:

```blood
v.place_anchor(anchor, spec, false, .Some(policy), true)
```

The final argument `out_of_flow` defaults to `false`. The existing
anchor spec, projection, identity, gate and input authority contracts
are unchanged. A non-overlay node, a gate-only declaration or a direct
parent other than Row/Stack cannot opt in; the call refuses without
marking the node. An accepted declaration whose target is absent or
occluded remains subject to the original projection refusal.

A marked overlay root ceases to contribute to its direct parent's
natural dimensions, line membership, gaps, weighted allocation and
justification. Its contents still use the ordinary layout kernel.
Fixed and Hug dimensions use their own size or measured content; Fill
uses the parent's actual allocated inner dimension. The normal
width-first pass wraps text at its actual width. Projection determines
placement and collisions and remains the authority for paint, hits,
semantics and stale-route rejection.

The layout marker is an initially empty bitset, two bits per declared
node (root excluded, parent owns an excluded root). The normal-child
walk skips only a marked root. It does not scan all anchors per child,
allocate marker storage on the default path, remove unanchored overlays,
or bypass the existing layout sweeps. Clearing the declaration clears
the used bits; the vector can reuse its capacity. No host ABI changes.

## Native replay

Use the [verified Blood 0.0.27 release and source](../../docs/blood27.md)
on arm64 macOS with Metal. The runner stages the exact
`mac-field-focus-roles-input` parent and the new
`mac-field-focus-roles-input-anchor-flow` child, using the same
release compiler and independent fixture.

```sh
scripts/anchor-flow27.sh "$pin27" "$new_evidence_directory"
```

Run the foreground task under the normal storage reserve/timeout guard.
The evidence directory is optional and must not already exist. The
runner removes its own disposable stage, retaining only explicitly
requested logs and PNGs. It verifies pristine controls, expects the
parent to fail exactly four strict geometry assertions, then requires
all candidate assertions and the retained affected-plane tests to pass.

## Observed native contract

Parent UI `06adbf25946918b1bbc12a2058ad13e5c795b2b356a952512cff1759a4d1387d`,
candidate UI `4660f81c6dcc67ae3f0a2ade68f82824cd1661f9c090bdb84141cc2dcea59684`.

On the previous profile, a Hug Row's width changes from 66.070 to
210.070 pt on opening a 140 pt anchored panel, displacing its neighbor
from x=74.070 to 218.070 pt. The candidate preserves both rectangles.
In a fixed 20 pt centered Row, the legacy placement moves the 16 pt
decorative canvas from x=2 to −70 pt; the new opt-in keeps x=2.
In a wrapped Row, legacy opening grows the owner height 54 to 124.977
pt; the candidate remains 54 pt with the same second-line geometry.

A 278 pt Fill-width intrinsic trigger alongside an ordinary action
keeps both base allocations stable when opened. The legacy panel moves
the action from y=11.732 to 59.709 pt (Fixed width) or 67.953 pt
(Fill width), and the following control from 67.465 to 163.418 or
179.906 pt. The new opt-in preserves the original action and following
rectangles for both modes. The descriptions wrap to their measured text
heights and both rows remain inside their panel with full semantic
bounds. On resizing the Fill case, 278→160→278 pt, the panel grows
171.906→287.328→171.906 pt and the restored frame returns to the same
geometry. Actual picks and Escape use the existing route and focus
logic; an old accepted route is rejected after dismissal and a missing
target admits no new action.

Ordinary unanchored overlays and explicit default-path placements
retain their previous contribution. A deliberately height-capped panel
does not admit the omitted row and a click outside the clipped surface
does not deliver it.

This is a direct native engine qualification. It does not certify
browser backends, other profile compositions, OS assistive technology,
physical displays or animation-driven collision reflow.

Pristine prerequisites 49/49, exact parent 3/7 (four expected geometry
failures), candidate 9/9 and 80 retained affected tests all passed. The
retained tests cover slab layout, constraint flow, anchored overlays and
the earlier fixed-owner inline Hug contract. A separate broader
`slab_tests.blood` replay encountered the historical Style size
assertion (#398: 456 bytes expected, 488 actual); an exact parent run failed
that same assertion. The Style source and test are unchanged. It is
not part of this scoped pass and no historical check is modified.

The unchanged patch also applies to the ten common native inline-Hug
predecessors and two full-reveal Web predecessors in a source-only
stage, with the D3D11 renderer verified against its exact lock. These
are applicability observations, not another profile's native or Web
compiler qualification. A caller using the sixth argument must select
a profile that contains the declaration; the existing five-argument
calls retain the original behavior. Do not use a per-renderer
component workaround to bridge unqualified leaves.

## Source compatibility

The additional native leaves apply the same `anchor-flow` patch to the
existing inline-Hug/input-role profiles. The ordinary Mac leaf remains
the ancestor of the outline and accepted-trace leaves; the active-trace
leaf remains a child of the trace leaf, the field and outline-trace
leaves remain children of the outline leaf. Every complete postimage was
staged independently from the verified .27 source, including the
separately pinned D3D11 renderer source. These checks establish exact
source compatibility, not native runtime or accessibility qualification
on every renderer. The Mac field profile's native execution evidence
above is unchanged and uses Instant motion. The additional quiescent cap
rule is qualified only in the two Web leaves; native non-Instant collision
remeasure is not claimed. See the [browser qualification](../web-anchor-flow27/README.md)
for the two combined Web host profiles.
