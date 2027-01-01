# Fully clipped field reveal

Run `scripts/scroll-full27.sh <Blood 0.0.27 pin>` on arm64 Mac. The runner verifies the pinned toolchain and stock gates, stages the opt-in leaf, and runs seven direct native checks. Its private toolchain, database and staged sources are removed on success or failure; retain stdout for receipts.

The prior [partially clipped profile](../scroll-focus27/README.md), its runner and its two full-traversal counterexamples remain unchanged. This successor expands the ordinary vertical-scroll field case without making entirely hidden controls clickable or introducing a second traversal order.

## Single authority

The route projection merges feasible fully clipped single-line editable fields into the existing confirmed `FrameData.tabs` sequence in declaration order. It does not add a pointer hit, control row or field route for a hidden target. An ordinary hidden button remains outside that sequence. The same geometry calculation admits a candidate and executes its reveal; it uses the existing inward clip rectangle, laid scroll range and authoritative `Ephemera` scroll values at the projection time, not a logical offset inferred from rounded screen positions.

The operation preflights every ancestor and available scroll-state capacity before changing any offset, then walks the same path again to apply the minimal adjustments. It has no fixed nesting-depth limit of its own and does not evict an unrelated scroll entry. Non-unit scale, rotation, active motion, a non-scroll clip, a virtual List, rounded scroll clip, an anchored scene or an oversized field decline the operation. Entirely clipped fields in an overlay scene remain excluded from this new admission, rather than bypassing an existing modal rule. Horizontal reveal and arbitrary transformed geometry are not qualified.

A hidden Tab request retains the previous focus until reveal produces a visible candidate. If an intervening wheel or unsupported geometry prevents the operation, it does not clear the previous focus. Stationary focus never follows ordinary manual scrolling.

In deferred mode an unconfirmed newly mounted candidate cannot scroll. Its first exact Displayed receipt may nominate an already live field owner; the next paint can reveal it. Only the visible receipt admits its focus and pointer route. A dropped reveal paint cannot activate the proposed field; its scroll request was already accepted by the preceding receipt, but the visible input route is still unchanged. The new deferred test intentionally requires visible receipt activation rather than the first-hidden-receipt focus assertion in the historical counterexample.

## Exact qualification

The unchanged partially clipped parent has UI SHA-256 `a6995bab40de7e7e0ccba0531e07ab16979166ee56331717b81761dfe23ac6f7`. This leaf, `mac-orphan-portal-focus-multiple-lists-inline-anchor-hug-select-only-fields-full-reveal`, adds `full-field-reveal` (patch SHA-256 `6fa59ee465be6e37fe7d8808af081c0b522072a2927508bb9e1527be03040024`), exact UI SHA-256 `17c50f7e9fc8371dea1dbd7deff93d722ee873f922f85badd5f995b59974cc40`. Blood source and compiler are the same official 0.0.27 Mac pin as the preceding fixture. Stock 49/49 were already collected on that exact pinned stock input; the final replay reused the verified toolchain and exact staged leaf.

Seven direct native checks executed and passed, with zero failures or refusals:

- All three preceding partial-scoped cases passed unchanged, including real Metal body readback, semantic and hit geometry, nested and asymmetric clip origins, and the 0.8-scale control.
- The preceding nested fully clipped traversal is now green: the third field at y=316..348 moves to y=268..300, with inner/outer offsets 18/30. Fourth field uses 84/30; reverse Tab returns to first at 34/30. One confirmed tab sequence, ordinary hit and semantic geometry remain aligned.
- An explicitly appended fully clipped field is revealed to y=268..300 at offset 96, with real Metal body and exact semantic/hit geometry. After manually scrolling to 12.3, reverse Tab reveals the preceding field at 30.000011. A wheel between hidden Tab request and frame leaves offset 22.3 and the previous focus intact; a new Tab reveals at 96.000015. The presented field remains exactly y=268..300. Offset comparisons use a 0.0001-point tolerance for f32 addition, not tolerance on the presented field bounds.
- A dropped hidden candidate never scrolls, focuses or installs a hit; neither does a late Displayed receipt when the key has been retired and reused as a new owner before confirmation. Accepted hidden nomination itself still has no pointer route. A dropped reveal paint cannot focus or expose the new target. A subsequent valid visible receipt activates the correct field.
- Disabled, covered, non-scroll clipped, 0.8-transformed and oversized fully clipped targets were refused on both request and traversal, with no offset changes. Ordinary hidden buttons are not added.

This qualifies the two ordinary-field examples within the declared scope, not arbitrary hidden components. Physical display and input, other platforms and Web are separate; no new Web leaf or host ABI is introduced. Roll back by selecting the unchanged partially clipped parent profile.
