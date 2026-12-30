# Ordered field candidate for Blood 0.0.27

[Issue #287](https://github.com/pyro-swift/vein-ui/issues/287) remains a release gate. The [original counterexamples](../../docs/mac-field-route27.md) and qualified profiles remain unchanged. Run these commands from the repository root on an arm64 Mac with Metal.

```sh
scripts/mac-field-route27.sh /path/to/Blood-0.0.27-pin --baseline
scripts/mac-field-route27.sh /path/to/Blood-0.0.27-pin --ordered
```

Both commands check the historical stock log. The first also checks both staged logs byte for byte. The second applies [the ordered layer](../../patches/blood-v0.0.27-mac-field-ordered.patch) to verified disposable `mac` and `mac-outline` workspaces. The [probe changes](ordered-probe.patch) opt the existing tests into the candidate. Unmark acceptance and explicit replacement ranges have separate client candidates and are excluded here. Both commands use the native headless client. The staged profiles use a synthetic receipt clock. In ordered tests the [headless clock control](expiry-clock.patch) freezes native input and Runner on one thread, advances in nanoseconds, and records the display time separately from the poll.

## Contract

A caller opts in with `ui.FieldSpec { binding_generation: generation }`. Keep this nonzero value through unrelated updates and the field’s own edits. Supply a fresh generation for a new draft, reset or different recipient, even when the key and bytes are equal. Zero keeps the usual presentation timestamp check.

- Each accepted display starts or continues a window-local editing interval. Continuity requires the same admitted target, generation, live revision, directional selections and composition. Focus and editing transitions advance an epoch, including a trip away and back. The original event timestamp must fall inside that interval. When a commit and a new interval share a timestamp, the shell reports how many commits were already queued under the window lock. Runner rejects ties in that prefix, including headers from an interrupted turn. Later commits can share the same timestamp. A named key or activation still requires the latest display.
- For a bound field the Mac shell records a loss of window focus under the window lock before it tries to deliver the ordinary blur notification. The window stays unfocused through redraws. A return remains visible to Runner even when both transitions precede its next poll. Runner retires the old submission and requires a confirmed display after return. The regular lifecycle events still use Blood’s inbox.
- During a pending receipt the native inbox keeps the edit and its following input together. Lifecycle and descriptor wakes can pass. Runner preserves an already-polled, undecoded prefix in its existing event buffer on interruption. The normal host FIFO owns committed bytes. The host coalesces superseded preedit snapshots. Only the latest polled header can read the current snapshot, even if two candidates share a timestamp.
- A timer can change the model between admission and decoding. Before resuming dispatch, Runner checks window focus and the current native mark again. The driver checks the editing basis after the timer. The scratch declaration must match the generation in the displayed request. A rebound simple field resets its retained editor through `TextField.set`, including undo and selection.
- A display up to and including 500 ms after arming preserves eligible input, even if Runner polls later. A later display still confirms the exact submitted frame and starts a new edit interval. Held text and composition from the expired interval are discarded.
- Failed submissions and retired hosts discard continuity. The rejection path consumes paired bytes. The [additional tests](ordered-tests.inc) include interruption, a mid-batch focus transfer, equal-byte replacement, explicit opt-out, disabled editing, stale activation, hidden windows, resize and a fresh edit after rejection.

## Evidence boundary

The standalone ordered replay passed 30/30 cases on each profile. The [clock tests](expiry-tests.inc) check equal timestamps and distinguish a delayed poll from presentation a nanosecond past the deadline. The held sequence produced `r`, `rr`, `rré👩‍💻` and then `rré👩‍💻!`. The baseline reproduced three failures in six stock tests and six failures in fifteen tests per staged profile. These counts describe scripted cases only.

The [headless focus probe](clock.patch) withholds one blur notification. Before the correction, a queued `r` reached the unchanged empty draft after an immediate focus return. The [blur test](ordered-tests.inc) now checks that the draft stays empty, the pending bytes drain, and `!` reaches the same field once after display. It also rejects one character while focus remains away or after return before the next display. This models an unavailable notification directly. It does not exercise a busy inbox or change OS focus.

Measure lock duration for window focus checks, inbox scans and shifts when extracting lifecycle events on a real host. Also measure allocation and copy costs when Runner grows the event buffer around an interrupted batch. The [framework budgets](../../docs/framework-exam-budgets.md) remain unverified for this candidate, including input-to-visible p95 at most 100 ms, peak RSS at most 512 MiB and zero new submissions or encodes across 60 settled idle ticks.

This replay does not establish live E01 overlap, compositor timing, physical IME behavior, a timeout under load or general multi-window qualification. Recheck combined candidates and live receipt gates before considering a profile change.
