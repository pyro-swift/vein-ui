# Accepted modal scope authority (native, partial [#402](https://github.com/pyro-swift/vein-ui/issues/402))

An explicit modal anchored overlay can block earlier controls without using a
full-screen geometric backdrop. The accepted anchor policy, not its paint
style, owns the route floor. The native opt-in keeps the prior geometric
behavior when no modal policy is declared.

## Replay

```sh
scripts/modal-authority27.sh "$pin27"
scripts/modal-authority27.sh --controls "$pin27"
scripts/modal-authority27.sh --baseline "$pin27"
```

The default selects the sole new profile
`mac-field-focus-roles-input-anchor-flow-action-reveal-groups-modal-authority`
with Blood 0.0.27 UI SHA256
`67fe9865e303d6a7b133d88d927a14a4840803081216e843a094d9417e9ad23d`.
The controls and strict negative replay the prior
`mac-field-focus-roles-input` profile; the latter intentionally requires a
nonzero result on actual assertions. A compilation refusal is not a
reproduced failure. The runner reclaims its private compiler and stage on
exit. For rollback, select the unchanged parent profile.

## Before the patch

The initial arm64 native compiler ran a real Scene against FakeShell on
`mac-field-focus-roles-input` (UI SHA256
`06adbf25946918b1bbc12a2058ad13e5c795b2b356a952512cff1759a4d1387d`).
Both initial controls passed; four strict requirements failed after actual
execution:

| Case | Observed |
|---|---|
| Explicit modal, with or without geometric `blocks_input` | Base control/pointer admitted, raw click plus direct activation dispatched twice, earlier overlay dispatched once, wheel moved, previous field focus retained, key/Tab leaked, text commit wrote `q`, and the base AX node remained emitted. Modal and later owned overlay both received their real pointer actions. |
| Accepted deferred modal during held gestures | Ordinary Up delivered once, captured handler Up delivered once without Cancel, and base focus remained. A regular old-stamp direct pick was already rejected. |
| Actual host mid-batch frozen snapshot | Old direct pick delivered once after a modal frame was displayed. |
| Same-geometry policy toggle | Dropped true kept old base routing correctly; displayed true still did not bar it. Returning false retained the owner generation, rejected the old stamp and admitted a fresh click. |

The rejected-presentation and non-modal controls matter: revoking all
owners at declaration time would invalidate valid behavior.

## Scope and design

`Routing.prepare_at` uses the existing accepted dismissal stack. The
topmost visible explicit modal establishes the floor; the same layer
predicate constrains hit projection, route sidecars, focus and semantic
visibility. No second traversal order or synthetic pointer targets.
The existing anchored-owner placement rule continues to govern which
later portals may appear above the modal.

The displayed receipt revokes earlier focus, editing, keys, scroll,
ordinary press and custom/drag captures. A retained capture's existing
Cancel callback is drained rather than delivering its old Move/Up.
A dropped receipt leaves the old route and capture intact. A frozen
batch cannot re-target queued input across a newly accepted modal floor.
Later admitted owners remain usable.

The final native run passed **11/11** direct tests: both policy/blocker
combinations, held and dropped gestures, same-geometry receipt boundaries,
stale frozen picks, upper owner retention, wheel/momentum revocation,
exactly-once scoped outside dismissal versus disabled dismissal, legacy
partial and full geometric blockers, and nested modal drop/confirm/restore.
Existing projection, accessibility and input regressions ran on the
identical staged UI: 15/15, 32/32, and seven scoped input tests.

## Limits

This qualifies native Scene behavior from the pinned compiler and direct
retained receipt runner, not physical AppKit/Windows/Linux display, native
screen reader exposure, or general cross-host modal readiness. No existing
profile has changed. No Web profile is enabled here. Independent browser
trials passed ordinary modal input and AX checks. A separate persistent
paint refusal reproduced a hidden pointer action while the accepted frame
counter and accessibility tree remained on the prior frame. Web presentation
authority remains unresolved ([#412](https://github.com/pyro-swift/vein-ui/issues/412)).
[#402](https://github.com/pyro-swift/vein-ui/issues/402) remains open.
