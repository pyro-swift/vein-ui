# Ordered field candidate for Blood 0.0.27

[Issue #287](https://github.com/pyro-swift/vein-ui/issues/287) remains a release gate. The [original counterexamples](../../docs/mac-field-route27.md) and qualified profiles remain unchanged. Run these commands from the repository root on an arm64 Mac with Metal.

```sh
scripts/mac-field-route27.sh /path/to/Blood-0.0.27-pin --baseline
scripts/mac-field-route27.sh /path/to/Blood-0.0.27-pin --ordered
```

Both commands check the historical stock log. The first also checks both staged logs byte for byte. The second applies [ordered.patch](ordered.patch) to verified disposable `mac` and `mac-outline` workspaces. The [probe changes](ordered-probe.patch) opt the existing tests into the candidate. Unmark acceptance and explicit replacement ranges have separate client candidates and are excluded here. Both commands use the native headless client. The staged profiles use a synthetic receipt clock.

## Contract

A caller opts in with `ui.FieldSpec { binding_generation: generation }`. Keep this nonzero value through unrelated updates and the field’s own edits. Supply a fresh generation for a new draft, reset or different recipient, even when the key and bytes are equal. Zero keeps the usual presentation timestamp check.

- Each accepted display starts or continues a window-local editing interval. Continuity requires the same admitted target, generation, live revision, directional selections and composition. Focus and editing transitions advance an epoch, including a trip away and back. The original event timestamp must fall inside that interval. A named key or activation still requires the latest display.
- During a pending receipt the native inbox keeps the edit and its following input together. Lifecycle and descriptor wakes can pass. Runner preserves an already-polled, undecoded prefix in its existing event buffer on interruption. The normal host FIFO owns committed bytes. The host still coalesces superseded preedit snapshots.
- A timer can change the model between admission and decoding. The driver checks the editing basis again before dispatch. The scratch declaration must match the generation in the displayed request. A rebound simple field resets its retained editor through `TextField.set`, including undo and selection.
- Failed submissions and retired hosts discard continuity. The rejection path consumes paired bytes. The [additional tests](ordered-tests.inc) include interruption, a mid-batch focus transfer, equal-byte replacement, explicit opt-out, disabled editing, stale activation, hidden windows, resize and a fresh edit after rejection.

## Evidence boundary

The standalone ordered replay passed 24/24 cases on each profile. The held sequence produced `r`, `rr`, `rré👩‍💻` and then `rré👩‍💻!`. The baseline reproduced three failures in six stock tests and six failures in fifteen tests per staged profile. These counts describe scripted cases only.

This replay does not establish live E01 overlap, compositor timing, physical IME behavior, a timeout under load or general multi-window qualification. Recheck combined candidates and live receipt gates before considering a profile change.
