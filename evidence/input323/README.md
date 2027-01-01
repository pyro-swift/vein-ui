# Keyboard continuity on Mac (#323 under #319)

**Retain Vein’s strict recipient checks.** In the Blood HEAD run,
typing `x` during the status refresh produced one edit. Replacing the
Draft callback at identical key and bytes also produced one edit, this
time in the **new** recipient. The external observer read `x` from Draft
in both cases. An unchanged label, focus and final text would have hidden
the redirect. Rune showed the corresponding button risk. When First
disappeared after Space was queued, Second received focus and fired once.

## Observations

One trial per cell and phase, on the same Mac. [Default traces](baseline.json)
contain the 84 trials. [Explicit Rune buttons](explicit.json) isolate 15
more. Each log includes unsuccessful outcomes. These are discrete case
results, not failure rates.

| Status refresh only | Blood HEAD | Rune default | Upstream GPUI |
|---|---|---|---|
| Tab and Shift-Tab | First and Second respectively | stayed on Draft | First and Second respectively |
| x and field Space | one edit each | one edit each | one edit each |
| button Space | First once | First once | First once |
| button Enter | First once | silent | First once |

For example, `blood-xd0` shows the post at uptime 2153659.291677083
and application observation at 2153659.293894375. The remote read at
2153659.871797 found Draft containing `x`. In `blood-xd2` the replacement
callback count was one. In `rune-bd3`, posting at 2153758.759367542
preceded the focus move to Second at 2153758.759531125 and local dispatch
at 2153758.760147167. Second fired at 2153758.767615833. Thus the post
predates removal, while observed dispatch follows it. This does not show
a framework replaying an already accepted key.

Every row above held before, during and after the refresh. Blood and GPUI
observed a single focus step on each traversal. Their swapped chains
selected Second forward and First backward for both queued and fresh
events. Default Rune stayed on Draft. Blood and GPUI sent both queued
edits to the replacement field. Rune recorded zero edits and no final
field focus observation, so rejection on ownership grounds is unproven.
Neither Blood nor GPUI fired a button after removal. No trial fired the
new Replacement button. Rune retargeting Second still violates a policy
requiring the original recipient at post time.

All three recorded one edit for each changed-interval post. Blood sampled
First between focus requests and Draft on the next turn. Rune observed
First, local down/up, then Draft and an edit. GPUI observed intermediate
First synchronously but no second Draft focus notification. That return
is inconclusive. No unchanged edit was lost or duplicated.

All 168 external baseline samples showed an active process. Blood exposed
a field or button 54/56 times and a window twice after removal. Rune
exposed controls in 26/56 samples. GPUI exposed only its window, so
independent control focus is unsupported there. The local event monitor
saw ordered down/up in all Rune and GPUI trials and no events in Blood.
Blood's dispatch time stays unknown. Some Blood traversal logs include
an IMK wake error. This trial never initiated composition.

The separate Rune arm added only `.tab_always(true).press_on_return()`
to the buttons. Tab and Shift-Tab moved one step each and Enter fired
First once per phase. Both directions used the new chain on queued and
fresh tests. Both queued Space and Enter fired Second once each after
removal, corroborated by external AX focus on Second. This distinguishes
default button policy from refresh loss without inferring OS preferences.

## What this measures

Each process opens one 400 × 280 pt window with Draft (empty), First and
Second. Programmatic focus starts on Draft or First. A status label ticks at
one and two seconds. On the first tick the main thread enters the refresh,
posts a down/up pair through AppKit's **local** queue for the key window
and changes the model. Separate trials instead post at 0.75 or 1.25 seconds.
A lost foreground window aborts the trial. Polling drives the test, so this
is unsuitable for idle cost measurements.

The observed overlap is the **post inside the application refresh**. The
event can be dispatched after the callback returns. This tests a queued key
across an update, including whether it reaches a different recipient.
Submission, GPU completion, confirmed display and physical key time are
unobserved in all three programs. Overlap with a pending display is therefore
**inconclusive** even when an application callback succeeds. None of these
results qualify IME composition, physical keyboard input or the E01 gates.

### Reading a trial

The raw JSON maps each filename stem to the combined trial log. The
classifier accepts a raw JSON file in place of the directory. Its exit
code checks coverage and timing, with a 100 ms tolerance per tick.
Recorded counterexamples remain valid measurements. The final column
reports whether the local monitor observed both events in order.
The filename suffix uses three characters.

| Position | Values |
|---|---|
| Gesture | t Tab, s Shift-Tab, x printable x, f field Space, b button Space, e button Enter |
| Post | b before, d during, a after |
| Change | 0 status only, 1 swap First and Second, 2 new recipient with identical Draft key and bytes, 3 remove First and insert Replacement, 4 request focus away and back |

Times are seconds of system uptime. START is the initial focus request.
BEGIN and MARK 10–14 bracket the first refresh mutation. SECOND starts
the second. POST and EVENT record key code and up flag at queue insertion
and local event monitor respectively. MARK 101–104 denotes observed focus
on Draft, First, Second or Replacement, 100 no matching focus. MARK 50
records application change observation. RESULT gives First, Second,
Replacement counts, edits, edits observed by the replacement field and
literal final text between brackets. A single space is significant.

REMOTE is a separate process querying the child's focused accessibility
element, including foreground status, role, name and text field value.
AX is the process-local accessibility query. A dash means unavailable.
Only a named element or an unambiguous role can corroborate focus.
An application focus callback alone cannot establish independent focus.
No keyboard input is posted through the accessibility API.

### PARTIAL external field evidence

In the baseline, 18 Rune trials returned AXTextField Draft on the second
poll. Neither replacement trial did. All 56 GPUI polls returned AXWindow.

[Explicit GPUI roles](roles.json) add an ID, TextInput role, label and
current value to the example's focused div, and roles and labels to the
buttons. All ten external polls still returned AXWindow.
[Tree query trials](tree.json) additionally request the focused window's
AXChildren before polling focus. The observer saw empty Draft before all
three Rune events and Draft containing x after xd0. After xd2 and fd2 the
focused element was unavailable and Rune recorded no edits. GPUI returned
AXWindow on all six polls, including when the new recipient recorded an edit.

These are separate diagnostics. #323 owns independent focus verification
for GPUI's Mac accessibility adapter and Rune after field replacement.
Neither case qualifies for field continuity. Missing AX data cannot establish
focus loss or identify a recipient.

### Controls and scope

- Blood uses upstream View.field, View.button and ui.app.Runner with a
  5 ms idle wait. Focus is sampled through Scene.focused after each turn.
  Draft replacement selects a different callback. MARK 50 is the next
  turn observation, so multiple changes can coalesce. This isolates the
  ordinary path targeted by Vein. The pinned Vein receipt patch is absent.
- Rune uses single-line TextEdit and focusable press targets with no custom
  keyboard bindings. Tx wakes the poll after 10 ms. The replacement creates
  a new TextEdit and callback. Focus and edits use element callbacks.
- GPUI builds the pinned upstream input example's TextInput in the staging
  directory. The trial binds Tab and Shift-Tab to focus_next and focus_prev,
  following the upstream tab_stop example. Buttons use track_focus and
  on_click. Each frame polls the driver. The replacement creates a new field
  entity under the same ID and focus handle. Focus uses on_focus and edits
  count observed content changes, which may coalesce notifications.

A changed editing interval requires observed focus loss and return. Blood
and GPUI request both in one update, while Rune restores on the next poll.
A coalesced request or AppKit delivery before restoration leaves
the claim of post-restoration dispatch unqualified. Swapping the buttons changes the forward destination
from First to Second and the reverse destination from Second to First when
traversal wraps.

## Reproduce

Use clean checkouts at these revisions and a fresh staging directory on a
logged-in arm64 Mac with Accessibility access. This run used macOS 26.5.2
(25F84), Apple clang 21.0.0 (2100.1.1.101) and Rust 1.100.1.

| Environment variable | Source |
|---|---|
| BLOOD | upstream Blood `5efea40fba346e8f81540ba851b9c5e12fbde042` |
| COMPILER | matching stage-1 blood executable with adjacent std-store |
| RUNE | anomalyco/rune `a9c429fe8c2e4815d49437b196edeb5909c634c6` |
| GPUI | zed-industries/gpui `17109f07a5a7f75b484de73404341b40497c957a` |

From the repository root, run the foreground command alone.

```sh
dir=$(mktemp -d)
f=fixtures/input323
python3 -B -m unittest discover -s "$f"
python3 "$f/build.py" blood "$BLOOD" "$dir" --compiler "$COMPILER"
python3 "$f/build.py" rune "$RUNE" "$dir"
python3 "$f/build.py" gpui "$GPUI" "$dir"
scripts/run-mac-onscreen-gates.sh "$dir" --input323
python3 "$f/trial.py" "$dir"/trials-* --save baseline.json

policy=$(mktemp -d)
python3 "$f/build.py" rune "$RUNE" "$policy" --explicit-buttons
CONTROLS323=rune CASES323="tb0 sb0 eb0 td0 sd0 ed0 ta0 sa0 ea0 td1 sd1 bd3 ed3 ta1 sa1" \
  scripts/run-mac-onscreen-gates.sh "$policy" --input323
python3 "$f/trial.py" "$policy"/trials-* --explicit-buttons --save explicit.json

ax=$(mktemp -d)
python3 "$f/build.py" gpui "$GPUI" "$ax" --explicit-ax
python3 "$f/build.py" rune "$RUNE" "$ax"
CONTROLS323=gpui CASES323="xd0 xd2 fd0 td0 bd0" scripts/run-mac-onscreen-gates.sh "$ax" --input323
TREE323=1 CONTROLS323="gpui rune" CASES323="xd0 xd2 fd2" scripts/run-mac-onscreen-gates.sh "$ax" --input323
```

[Build flags](../../fixtures/input323/build.py) use Blood build, ARC,
Cargo release with Rune direct-metal, text-system-core, text-edit,
a11y-tree and accessibility, and upstream GPUI runtime_shaders. The
standalone Cargo manifests start from the upstream lockfiles. SHA-256
digests after resolution and of the compiler follow.

```
c303038e8910483e9bcb03662a527b8d44968f777c270bff2e7066219700d12a  gpui/Cargo.lock
648198e4e204d4ba2bbf2ff14d8dc97b9faffedb25f11126499a57a7d18bed2f  rune/Cargo.lock
77c3289bdf54ad80005d02c73272d5be16039f1412893b8c95577f49a29335e7  blood compiler
```

## Decision boundary for Vein

**Retain** strict snapshot checks for #122, #125 and #126. The first
decision belongs at Mac receipt admission before draining a committed
payload. Keep event identity and ordering independent of graphics resource
retirement. Never authorize a target from the same key, equal bytes, a
current focus handle or a completed GPU command. Only the exact confirmed
receipt can promote a displayed snapshot.

- [#287](../../docs/mac-field-route27.md) owns ordered text delivery and
  the separate IME qualification. Its historical ordinary and outline E01
  controls ended at `Worke 0` and the experimental pair at `Worker 0`.
  The candidate needs the original window, binding generation, uninterrupted
  focus interval, text revision, selection and composition revalidated
  before one FIFO delivery. Reject on any mismatch.
- [#291](../../docs/mac-navigation27.md) owns traversal, field Space and
  activation. The earlier E01 controls measured refusals during pending
  presentation. Require identical eligible order and handlers for Tab in
  either direction. Field Space requires the same editor checks as text.
  Keep button Space and Enter strict through replacement and retirement.
  No general named-key replay follows from these trials.
- #319 owns missing comparative observations. Those historical E01 results
  use different builds and workloads. They are context, not a same-host
  rerun of the receipt-patched profiles. Keep their release criteria intact.
