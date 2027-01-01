# Drawing in remaining layout space

Run `scripts/draw-space27.sh <Blood 0.0.27 pin>` on an arm64 Mac. The runner first validates the pinned toolchain and stock workspace, then stages the unchanged `mac-field-focus` leaf and retained engine. It uses one 800×220 point offscreen scene. Changing an ordinary fixed-width sibling constrains the Fill pane; the drawing declaration never reads the viewport or a previous rectangle. The runner prints its private evidence directory. Reclaim that directory only after the runner has exited and any needed receipts have been saved.

## Direct View

The controls use a planned grid with four tracks (80-point minimum, four-point gap), a six-point vertical gap separates the group, bounded drawing and footer, and the drawing has a 64-point minimum and 120-point maximum. The existing layout distributes its remaining space.

| Actual offer | Fill pane width | Controls height | Drawing slot | Footer bottom |
| --- | ---: | ---: | ---: | ---: |
| Wide | 470 | 30 | 454×120 | 200 |
| Narrow | 280 | 64 | 264×98 | 212 |
| Restored | 470 | 30 | 454×120 | 200 |

Two fixed-size `PaintRect` commands pin to the start and end of the slot. Ordinary clickable children use the same anchors. Their presented Metal pixels, pointer hits, Space activation, selected flags and accessibility bounds agree through the transitions; the release of a press at the retired position is rejected. The footer remains reachable in both feasible offers. Accessibility bounds are parent-relative and are resolved through the public semantic path before comparison with global hit bounds.

An impossible offer has a 220-point root and pane, a 132-point control group and the intact 64-point drawing minimum. The footer occupies y=216–246, outside the viewport. Default overflow still has an outside hit; explicitly clipping the root and pane rejects that hit without changing the geometry. This is an impossible minimum, not a successful fit or a reason to shrink the minimum.

A fixed 454×120 `canvas_static` is the negative control. It fits the initial slot exactly; on the same narrow offer it stays 454×120. The trailing mark no longer covers the live target in the presented pixels, even though that target correctly moved and still accepts input. Restoring the wide offer restores alignment. A fixed leaf does not receive the allocated size during declaration.

One additional direct test exercises deferred submission: the accepted route remains until a subsequent receipt is displayed, a dropped candidate cannot activate a target and a retired stamp cannot act after replacement.

## Retained nodes

Retained `Canvas` requires fixed width and height. The existing spatial-paint fixture checks fixed geometry and rejects a Fill canvas. Here the relevant new context is an actual weighted sibling and wrapping control group competing with a bounded drawing and an ordinary footer. The fixed leaf remains 454×120 when the slot becomes 264×98. The ordinary targets keep their exact semantic and hit geometry. A dropped receipt retains the previously accepted target; the dropped and retired picks cannot activate it. Replacing the fixed canvas with a Fill canvas returns `KeyError.Invalid` without changing the revision or the accepted route. The existing target and footer still activate exactly once, and the wide slot is restored. The drawing is a descendant of the allocation, rather than a peer layout supplied by the consumer.

## Qualification receipt

- Engine revision: `65d5e46b8af64a2b96ae0b6d496e0cd802d19be8` (engine tree `6083a51b92dbbeff2e0d19babcf5d6cd1727b839`).
- Blood source: `635fdfc3b31d20361847ba01d5da6d3fd8193937` (official 0.0.27 arm64 Mac compiler).
- Historical Mac leaf: `mac-field-focus`, UI SHA-256 `d4e42757ee053aef036fa335cec9f15e1bfe4573b4f32f9bc9205fe8e41f8bb4`.
- The subsequent integration base `cafad8cf7d4763a7882b6bc71c225668c2b99255` adds a different opt-in select-only leaf; the engine tree, staging helpers, selected leaf and fixture inputs are unchanged. The native receipts were collected at the preceding revision, not rerun at this integration base.
- Stock workspace: 49/49; direct View: 3/3; retained: 1/1. These are separate checks. The retained test uses FakeShell and submission receipts rather than Metal pixel readback.

## Scope and next seam

The finite rectangular case can be expressed today. This is not evidence that arbitrary polygons or line projections produced from the final slot dimensions can be drawn in the same accepted frame. No previous-frame size may stand in for the new offer, nor may a decorative surface acquire a second input owner.

If arbitrary size-dependent drawing is required, qualify the narrow extension that resolves the bounded local slot after sibling measurement and before presentation: the same geometry must determine the paint, routes and accessibility targets for that frame. A candidate which is dropped, superseded or refused must not install a corresponding input geometry. Keep the existing fixed canvas and pinned decoration contracts intact; the extension must be opt-in, so callers can roll back without changing previous profile identity. The qualification does not choose a new API.

This is offscreen Metal and staged receipt evidence; physical display presentation, Windows and Web are not qualified by this runner. No host or release leaf is changed.

## Proportional drawing in the assigned slot

```sh
scripts/draw-space27.sh "$pin27" --proportional
```

This independent replay leaves the historical cases above unchanged. It uses
ordinary percent-based flow declarations for one interior rectangular target
and regular title, value-axis, endpoint labels and footer. Both axes remain
allocated by the existing layout; the draw-time viewport stays 800×300
throughout. The local rectangle has x/y fractions 0.60/0.55 and width/height
fractions 0.20/0.20 of the plot; paint, semantics and hit bounds are that
same keyed node.

| Offer | Control rows | Plot extent | Target (global x, y, w, h) |
| --- | ---: | ---: | --- |
| Wide | 30 | 448×156 | 312.8, 157.8, 89.6, 31.2 |
| Narrow | 64 | 198×122 | 162.8, 173.1, 39.6, 24.4 |
| Restored | 30 | 448×156 | 312.8, 157.8, 89.6, 31.2 |

Native readback and routed pointer/keyboard activation agree. The title and
axis labels stay inside their allocated boxes, the endpoint label ends at
the actual plot edge, and the footer remains reachable. In a separate
deferred receipt replay, the unconfirmed replacement cannot activate a
target, and dropped and retired stamps cannot replace accepted routing.

The negative uses two ordinary local-point triangles attached directly
to the Fill plot, not a fixed canvas child. The sampled interior pixel
of the accepted target is green in the wide offer and unpainted in the
narrow offer, even though the ordinary rectangle and its semantics still
fit. Restoring wide restores the mesh alignment. This is the limitation
of absolute local coordinates, not a failure of the layout solver.

A predefined rectangular projection with fixed label and target topology
is therefore possible. A size-dependent topology is a separate problem:
for an illustrative 80-point sampling budget the two actual plot widths
yield room for five versus two samples; the declaration's viewport
is unchanged. This fixture does not choose or implement a sample policy,
arbitrary line/curve projection, point-width stroke behavior, adaptive
label admission, or a new canvas interface.

Qualification used the .27 source `635fdfc`, native offscreen Metal,
profile `mac-field-focus-roles-input-anchor-flow-action-reveal-groups-hidden-action-reveal-preferred-fit`
(UI SHA-256 `37c163fc956dbe291d40db10de104af9c37d78b94b19fabc75e280358f7e74f0`).
The pinned prerequisite controls were 49/49; the independent proportional
checks were 2/2 after correcting a fixture-only identifier, using the
same staged compiler and explicit test selectors. The deferred case uses
OutlineText and FakeShell. No physical input, compositor scanout, Web or
Windows runtime evidence is claimed.
