# Focus reveal in ordinary scroll panes

Run `scripts/scroll-focus27.sh <Blood 0.0.27 pin>` on arm64 Mac. The runner stages the opt-in `mac-orphan-portal-focus-multiple-lists-inline-anchor-hug-select-only-fields-partial-reveal` leaf after the stock checks. Its default gate selects only the three partially clipped cases. Add `--baseline` to run the historical profile and `--require-full` to require the two additional, still-failing fully clipped cases after the partial gate. The runner owns its private toolchain, database and stage. These are removed on ordinary success or failure; retain stdout for the qualification receipt.

The cases use an ordinary `View.open_scroll`, regular single-line fields, a fixed label space within each row and a normal append action. The app requests focus by identity using `Cmds.focus`. It does not know the scroll offset, calculate a window-relative field coordinate or manipulate displayed layout.

## Baseline, 6f683e6

Stock checks passed 49/49. Engine leaf: Blood 0.0.27 source `635fdfc3b31d20361847ba01d5da6d3fd8193937`, `mac-field-focus` UI SHA-256 `d4e42757ee053aef036fa335cec9f15e1bfe4573b4f32f9bc9205fe8e41f8bb4`.

- In a 340×300 point scene, four fields at y=34..66, 100..132, 166..198 and 232..264 received ordinary Tab focus without scrolling. Adding a fifth field focused it at y=298..330, still at scroll offset zero. Thirty points of its height remained clipped. A deferred Displayed receipt followed by paint produced the same geometry.
- In a nested pane, the first two fields received focus at y=184..216 and 250..282. A third field at y=316..348 was fully outside the outer 300-point clip. Tab did not focus it. The inner pane occupied y=150..330; neither scroll moved.
- A dropped new-field receipt did not activate its target or change the scroll; the prior accepted append route survived. A subsequent request targeting a fully clipped field did not activate that field.

This is not a second tab order. On this profile, the shared projection adds a tab entry when it emits an enabled visible control hit. Fully clipped controls do not get such a hit. `Scene.scroll_of` and `scroll_range_of` are queries; `VList.scroll_to` serves a virtual list instead of this ordinary scroll. `Ephemera.scroll_by` is low-level engine state, requiring the offset and maximum. iOS has a private reveal operation tied to its surface focus and height; that does not qualify either direct Mac or Web.

An identity-based reveal for a **newly admitted partial field** can be treated separately from admitting and traversing completely clipped fields. The latter needs the same confirmed tab sequence to represent a reveal candidate independently of pointer hits; it must not make hidden or occluded controls clickable or permit a dropped owner to move a different field. A fix to the first case must not be mistaken for the second.

## Partial reveal candidate

The native opt-in leaf adds `partial-field-reveal` to the existing `mac-orphan-portal-focus-multiple-lists-inline-anchor-hug-select-only-fields` parent. It changes only the shared Scene step. It preserves every predecessor leaf and does not alter the route ABI, Web host, tab order or pointer hit construction.

Only a newly active, enabled field owner with an existing visible ring candidate is considered. Its current projected field rectangle and the existing scroll ancestor ranges determine the smallest scroll adjustment, beginning at the innermost pane. The same step projects the changed geometry before paint, pointer routes and accessibility. A stationary focused field is not followed on later redraws or manual wheel scroll. An explicit scroll movement in the same step takes precedence. In deferred mode a submitted but unaccepted focus cannot scroll; an actual Displayed receipt activates the owner, with reveal on the next accepted paint.

The historical-leaf trial was followed by exact native leaf replay after the scale and clipping-origin review. Exact replay results:

- Ordinary addition and traversal in Full motion: +30 points moved the field to y=268..300. Wheel moved the offset back to zero while focus remained stationary and invalidation did not bounce. The offscreen Metal field body was visible at the new hit and absent at that old sample after manual wheel scrolling. Forward / reverse Tab reused the existing visible sequence; reducing the content below the viewport clamped the offset to zero.
- Deferred partial focus: receipt admission preceded reveal; +30 points moved the field to y=268..300.
- Nested reduced motion: the third field was initially six points visible. The nearest viewport moved 18 points; the outer moved eight. The field was then y=268..300, semantically and interactively in the same location. Removing that accepted owner did not transfer its reveal; the inner content's ordinary range clamp returned its offset to zero.
- An asymmetric inner content inset (top 7, bottom 11) and a 3-point border gave pane y=118..298 and field y=263..295 after 31 points of inner scrolling. The field ends at the actual clip boundary, with no outer movement; Metal body, semantic geometry and pointer target agree.
- A 0.8 projected-scale control kept its admitted focus but remained partially clipped at y=235.2..260.8 versus a y=0..240 viewport, with both scroll offsets zero. The operation declines unsupported transforms rather than treating a projected delta as a logical scroll delta.
- Both wholly clipped tests remained genuinely red. No synthetic hit, accepted focus or offset change was observed for the wholly clipped target. The default partial gate excludes these tests; the full gate runs them separately and returns nonzero.

The operation declines anchored scenes because their capped remeasurement has a separate bounded pass protocol. It preflights the entire path for unit projected scale, no rotation, no active motion, square scroll clips, and no intervening non-scroll clip or virtual List. It uses the same inner clip helper as projection, rather than centering the content region. It does not introduce horizontal reveal or grant focus to a completely clipped target, nor reclaim manual scrolling after an intervening wheel. This is partial behavior, not closure of the full traversal issue.

Exact native parent UI SHA-256: `21ccd2ea836adadad41d237034351766067f8b286e04666442a3d499b2618c9b`. Exact candidate UI SHA-256: `a6995bab40de7e7e0ccba0531e07ab16979166ee56331717b81761dfe23ac6f7`. Patch SHA-256: `350f31db05d0e43fbfad98c475cb194f482efb7bf3cf9edfa4e210a5dcb05e11`. Stock 49/49 were collected on the identical pinned source before the trial. Exact candidate partial gate: 3/3, zero refusals. Independent full gate: 0/2, both named counterexamples reproduced, zero refusals. These are separate outcomes.

Rollback selects the unchanged parent leaf. Native offscreen rendering and staged receipt tests do not qualify physical input, AppKit display receipts or Web; browser qualification requires a separately accepted combined profile.
