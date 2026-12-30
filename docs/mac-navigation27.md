# Mac Tab and Space during a refresh · Blood 0.0.27

**Keep [#291](https://github.com/pyro-swift/vein-ui/issues/291) open and the [pinned profiles][profiles] unchanged.** The [E01 controls](../evidence/blood27-mac-navigation/README.md) reproduced Tab, Shift-Tab and field Space refusals in both profiles. The [ordered Space experiment](../fixtures/blood27-mac-navigation/field-space.md) covers only headless fields. A key code alone cannot authorize traversal, editing or activation.

## Earlier text trials

In [Kit’s 1 Hz exam][exam] at the [recorded pins][pins], [three navigation items and a theme button][items] precede [the page][rail] containing [Search jobs and Clear][search]. The [producer][producer] waits 230 ms after each of five Tab posts, then checks for the child’s focused `AXTextField` named Search jobs. Both [incomplete pairs][record] failed that check. Each outline child logged four `ROUTE` decisions and one `DENY kind=7` with `presented=0 identity=true pending=true focused=true`. The [decision log][decision] records window focus only.

| Outline child | Refused Tab | Refresh arm (ns) | Key 48 timestamp (ns) | Presentation for that arm (ns) |
|---|---:|---:|---:|---:|
| Control | 1st | 1984259247307875 | 1984259248438833 | 1984259266922917 |
| Bound field trial `6d705c2` | 2nd | 1984438905003250 | 1984438919193291 | 1984438929110917 |

The candidate routed its first Tab with timestamp `1984438684038500` before the refresh. The [key time][clock] is Blood’s host timestamp, also printed on the routing decision. The original local `overlap.txt` files are outside the saved pairs. Full-file SHA-256 digests and outline line ranges follow.

- Control, lines 105–131, `750afb9f828f8c9bdea383d6124912eb1789aec97088169c3c1d89b755185553`
- Candidate, lines 111–135, `74a6599f8d832937194f1c31cdb9c1208b807f4e4475e4d3cf3b09dce6c2442a`

The complete ordinary and outline traces passed [hash and replay checks][record]. The [checker][check] counts five routed Tabs without measuring each focus move. Space (49) routed **after** presentation and edited once in each child. The overlapping event was the second `r`. Focused AXValue ended at `Worke 0` in the [control][control] and `Worker 0` in the [candidate][candidate]. This synthetic evidence gives no failure rate or physical keyboard, VoiceOver or system IME result.

## Why the gesture matters

Blood [maps 48 and 49][codes] to Tab and Space. [Active composition][ime] can consume named keys before [kind 7 enters the inbox][inbox]. [Runner advances its cursor][runner] before Vein’s [receipt check][receipt]. Submission clears presentation time. A [refused key][deny] is consumed. The [ordered trial][ordered] extends admission only for commits and preedit. Waiting for the receipt alone leaves the overlapping key older than the new display.

- **Down.** The [0.0.26 probe for #272][down] tested a focus-owned button message. Rebinding can change that message on the same target. Mac [field defaults][defaults] use Down to move the caret to the line end.
- **Tab and Shift-Tab.** [Focused bindings and handlers][precedence] can override defaults. [Kit’s dialog][dialog] binds both directions. Otherwise Blood [walks the displayed targets][walk] forward or backward, skips failed admissions and wraps. With no focus it takes the first eligible target in that direction.
- **Space.** The [command bar][bar] has separate edit and activation recipients. By [default][defaults], plain Space types one space into the focused single-line field. On a button, Space or Enter can send the primary action. Preserve the [stale activation control][stale].

[Rune’s frame loop][rune] commits a changed tree before routing queued keys. For Vein, capture the displayed route at admission and recheck it after [display confirmation][confirm]. A new tree alone cannot prove continuity.

## Separate opt-in gate

1. Compare unchanged and opt-in builds of ordinary and outline E01 serially with the same producer cadence and refresh. Target Tab, Shift-Tab and field Space in separate trials. Keep missed overlaps and partial setups separate. Require `arm < key < presentation` for the [same host, window, device, layer, revision and serial][match].
2. Hold the original event in Blood’s existing buffer through settlement. Record order, modifiers, repeats, focus owner and generation, role, name and independent AX focus before and after. Revalidate the route before dispatch. If a handler could intercept the key, keep strict admission.
3. Require one step and zero actions per default traversal on an unchanged eligible chain, including reverse wrap. Only an earlier accepted step may advance the starting focus. For Space verify the [draft generation][draft], revision, directional selection and composition. Require one editor change, one callback, matching query and AXValue, and zero activations.
4. Reject on reorder, disable, replacement, changed binding or overlay, focus transfer including away and back, blur, resize, retirement or failed display. Exercise pending composition and repeated keys. Never turn a held field Space into a button press. Keep button Space and Enter on strict receipt checks. Require zero stale effects and exactly one fresh action after settlement.

Recheck the receipt, text and input gates before changing defaults. Never replay a refused key, add a Kit queue or change producer timing to avoid overlap.

[pins]: https://github.com/pyro-swift/vein-ui-kit/blob/88677cbfc7d288be5b4e2a90f571e3ee13387923/packages/vein/engine-lock.json#L1-L11
[profiles]: https://github.com/pyro-swift/vein-ui/blob/496ff9dba82ea412791a683422dfee25512816dc/patches/blood-v0.0.27-profiles.json#L61-L95
[exam]: https://github.com/pyro-swift/vein-ui-kit/blob/88677cbfc7d288be5b4e2a90f571e3ee13387923/examples/window-process-exam/main.blood#L3-L17
[items]: https://github.com/pyro-swift/vein-ui-kit/blob/88677cbfc7d288be5b4e2a90f571e3ee13387923/examples/window-task-monitor/main.blood#L94-L108
[rail]: https://github.com/pyro-swift/vein-ui-kit/blob/88677cbfc7d288be5b4e2a90f571e3ee13387923/packages/vein-ui-kit/sidebar.blood#L98-L119
[search]: https://github.com/pyro-swift/vein-ui-kit/blob/88677cbfc7d288be5b4e2a90f571e3ee13387923/examples/window-task-monitor/exam.blood#L297-L299
[producer]: https://github.com/pyro-swift/vein-ui/blob/6d705c2d34493ff9dbf4f8b6f3d97d00b4ac8f17/evidence/blood26-mac-field-route/replay.swift#L34-L62
[record]: https://github.com/pyro-swift/vein-ui/blob/11caae19915f22ea2c2b2e2e8bcbf6cbab3826f0/evidence/blood27-mac-field-route/6d705c2/README.md#L5-L29
[decision]: https://github.com/pyro-swift/vein-ui/blob/6d705c2d34493ff9dbf4f8b6f3d97d00b4ac8f17/evidence/blood26-mac-field-route/trace.patch#L45-L60
[clock]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/mac/shell_mac.m#L3510-L3513
[check]: https://github.com/pyro-swift/vein-ui/blob/6d705c2d34493ff9dbf4f8b6f3d97d00b4ac8f17/fixtures/blood27-mac-field-route/check-overlap.py#L49-L92
[control]: https://github.com/pyro-swift/vein-ui/blob/11caae19915f22ea2c2b2e2e8bcbf6cbab3826f0/evidence/blood27-mac-field-route/6d705c2/control.txt#L184-L205
[candidate]: https://github.com/pyro-swift/vein-ui/blob/11caae19915f22ea2c2b2e2e8bcbf6cbab3826f0/evidence/blood27-mac-field-route/6d705c2/candidate.txt#L188-L213
[codes]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/mac/shell_mac.m#L3160-L3174
[ime]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/mac/shell_mac.m#L3221-L3226
[inbox]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/mac/shell_mac.m#L3772-L3814
[runner]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/app/runner.blood#L1879-L1898
[receipt]: https://github.com/pyro-swift/vein-ui/blob/496ff9dba82ea412791a683422dfee25512816dc/patches/blood-v0.0.26-mac-receipts.patch#L128-L157
[deny]: https://github.com/pyro-swift/vein-ui/blob/496ff9dba82ea412791a683422dfee25512816dc/patches/blood-v0.0.26-mac-receipts.patch#L286-L302
[ordered]: https://github.com/pyro-swift/vein-ui/blob/6d705c2d34493ff9dbf4f8b6f3d97d00b4ac8f17/fixtures/blood27-mac-field-route/ordered.patch#L32-L50
[down]: https://github.com/pyro-swift/vein-ui/blob/37518d0b86cccae5e46a0de4ace0210f417601e5/docs/mac-navigation26.md#L3-L32
[defaults]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/step.blood#L4333-L4378
[precedence]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/view.blood#L3226-L3239
[dialog]: https://github.com/pyro-swift/vein-ui-kit/blob/88677cbfc7d288be5b4e2a90f571e3ee13387923/packages/vein-ui-kit/window_adapter.blood#L168-L188
[walk]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/step.blood#L4100-L4118
[bar]: https://github.com/pyro-swift/vein-ui-kit/blob/88677cbfc7d288be5b4e2a90f571e3ee13387923/packages/vein-ui-kit/window_adapter.blood#L61-L71
[stale]: https://github.com/pyro-swift/vein-ui/blob/6d705c2d34493ff9dbf4f8b6f3d97d00b4ac8f17/fixtures/blood27-mac-field-route/ordered-tests.inc#L134-L152
[rune]: https://github.com/anomalyco/rune/blob/c252ac8d0f4d19d40a32c353fe92500d6d6ea209/ARCHITECTURE.md#L89-L93
[confirm]: https://github.com/anomalyco/blood/blob/635fdfc3b31d20361847ba01d5da6d3fd8193937/pkg/ui/routing/routes.blood#L644-L665
[match]: https://github.com/pyro-swift/vein-ui/blob/496ff9dba82ea412791a683422dfee25512816dc/patches/blood-v0.0.26-mac-receipts.patch#L57-L66
[draft]: https://github.com/pyro-swift/vein-ui/blob/6d705c2d34493ff9dbf4f8b6f3d97d00b4ac8f17/fixtures/blood27-mac-field-route/search-binding.patch#L9-L35
