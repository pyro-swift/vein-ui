# Native task table: partial

Local Apple Silicon, macOS 26.5.2, Blood 0.0.22, on top of Vein
`09f4619`. The fixture owns its window and generates all data. No
process names, records, or counters from a running task manager are used.

Run `scripts/mac-inspector.sh <blood-0.0.22-pin> --task-table`. It must
return zero and print `TABLE_144_OK` to pass. [Original native
run](native.txt): **exit 52**. Do not close #144.

| Check | Result |
| --- | --- |
| Five columns; posted window wheel; bounded width change; native narrow resize to 520×300 pt; group collapse/expand | Passed before the failing tick |
| Stable PID/birth selection on reorder; stale action rejection; one collection Tab stop; scoped arrow/Home/End/PageUp/PageDown | Passed before the failing tick |
| Confirmed index, sort, expansion; known zero vs unavailable I/O | Passed before the failing tick |
| Three successive dataset replacements at 1 Hz with a displayed receipt per update | Failed on tick 1 |
| Portable dropped-frame replay and zero-based-coordinate rejection | Passed |
| VoiceOver, physical input, Windows and Linux, Aortask resource budgets | Not tested here |

The representative window was 720×300 pt at 2× backing scale. The table
used 700×180 pt, 20 pt rows, 40 pt overscan and the pinned host font.
The declared row cap is 32. The wide sample realized 15 rows (75 cell slots),
102 semantic nodes, 14 quads, 62 text runs and 1,346 bytes of spoken labels.
The bounded realization is not an O(1) claim about source replacement.

The owned fixture's live OS ledger sample was 134,299,648 bytes RSS, not
physical footprint or GPU residency. At the first one-second tick, rebuilding
the 100k source/index took 4.81 ms. A further 13.16 ms elapsed through the
terminal **dropped** receipt. That is not presented frame time. Twelve other
frames in this replay were promoted. An independent foreground rerun produced
the same first-tick failure; the host's terminal status was 2 with flags 0.
The test intentionally does not manufacture a display timestamp or retry a
dropped sampling tick as if it were the original frame.

The broader `scripts/keyed-collection.sh` run executed 283 tests before its
fail-fast stop; 282 passed, including all 22 keyed and all 27 identity tests.
The remaining `ui.Style` size assertion (456 vs 424 bytes) also fails on
unmodified `09f4619`. No size guard was changed. Mac inspector's five
existing fixture tests and repository invariants passed.

## Follow-up: native presentation availability

An opt-in diagnostic (not a runtime patch) compared the same owned window
and binary at one-second intervals, alternating unchanged-order and reordered
100k source replacement with visible selection changes. Both conditions
submitted real Metal drawables. Unchanged-order ticks displayed 0/3; reordered
ticks displayed 1/3. The five failed ticks also failed one bounded immediate
retry. The previous confirmed stamp survived every drop. The actual
addPresentedHandler callback returned presentedTime=0 on every dropped
frame; no immediate allocation, encode or permit failure was emitted.
[Raw A/B](cadence-ab.txt).

In two further runs, instrumenting the shell as well, all ten startup
submissions in each run received zero timestamps. After activation each
window had isVisible=1, isKeyWindow=1 and NSApp.isActive=1; neither hidden
nor miniaturized. macOS nevertheless reported no NSWindowOcclusionStateVisible
bit for any of these submissions. [Run 1](occlusion-1.txt),
[run 2](occlusion-2.txt).

The strongest current explanation is unavailable physical presentation,
not table ordering. It is not evidence of a renderer defect on an
unoccluded display. The native one-second cadence gate is **blocked** in
this environment, and the diagnostic does not promote a dropped receipt.
Once the window is actually unoccluded, rerun the unchanged strict gate
before claiming cadence qualification.

For diagnosis only, [diagnostic.patch](diagnostic.patch) applies inside
the verifier's staged `ws` directory after normal staging and before
build. The first A/B run used only its table and metal sections; the
second and third added the shell section. No diagnostic sources are
imported into the shipped engine or backend.

Core controlled-consumer native checks were completed on the earlier twelve
confirmed receipts: posted wheel translation/scroll, header click and CPU
sort, bounded column-width change, narrow window resize, group collapse and
reopen, stable selection/anchor, scoped keyboard navigation, receipt-bound
grid semantics, and rejection of old action/keyboard authority. Physical
mouse/keyboard input and platform accessibility were not exercised. The
source/index replacement measurement (4.81 ms on the original cadence run)
is independent of its terminal display outcome. Three successive 1 Hz
confirmed frames and their presentation latency remain unmeasured; the
portable receipt tests establish rejection, not physical display cadence.

## Review follow-up: controlled consumer checks

The original diagnostic patch above applies to the staged fixture at
commit `59c0191`, not this later amended tracer. The visible tracer now
posts pointer down/move/up and navigation keys to its own host inbox,
routes the returned native wire events through the Mac normalizer,
and computes the column width from a captured drag across the column
boundary. It requires the exact tab order (Name, CPU, one collection
scope, Group), and verifies selected and then cleared semantics before
the cadence loop. These amendments are compiled but still require
native confirmation: the one attempted visible run failed before the
first receipt (exit 11). No physical input or focus is forced.

Separately, the native headless queue probe passed all three pointer
and six keyboard round trips; it does not submit a frame or claim
display. The portable same-table capture test passed exact tab order,
capture crossing the column boundary, release without activation, and
180 to 228 pt width change. Fresh keyed collection tests: 23/23 passed,
including the new composed table test for insertion/filtering with
stable key and within-row anchor, removal of selected row, disabled
pointer/queued activation rejection, stale control rejection and
confirmed clear-selection. Existing tests cover page navigation and
selection, and stale/dropped-frame semantics. These are controllable
proofs using the real engine, not a substitute for the strict visible
fixture or physical assistive technology.

See [review run summary](review-followup.txt). Running the standard
`--task-table` verifier now exercises these queue and capture checks
before the visible tracer.
