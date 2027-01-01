# Mac retained window zoom (#76)

Run `scripts/run-mac-onscreen-gates.sh <0.0.22-pin> --live-scale22`.
The [source hashes](sources.sha256) cover the staged test, native shell,
Metal source, adapter and engine d9ca396. The [result](results.txt)
includes the executable digest. The gate combines the [receipt pump](../../fixtures/mac-a11y/live_promotion.blood.inc)
and [test](../../fixtures/mac-a11y/live_scale_tests.blood.in) in a disposable workspace.

A standard 420 × 210 pt AppKit window ran at 100%, 125%, 150%, 175%,
200% and back to 100%. One retained Tree received actual resize events.
At each change the prior transform, pointer down and snapshot were
unavailable. The observed logical extent shrank with zoom, the physical
target stayed constant and the effective scale matched density times zoom.
After timestamped native promotion the test checked the far endpoint and
the 80-point button's pixel width. Reapplying the same zoom left no backing
request. Routing a normalized click through the inverse of its pixel center
yielded exactly one action.

Call `sync_backing()` to establish the initial exact backing before
`set_ui_scale(milli)`. Request zoom between frames, drain the host resize,
then call `sync_backing()` again before submission. Ordinary windows
reject missing display observations and inconsistent backing dimensions.
If a target cannot be represented, return to a supported zoom and process
the new resize. Repeating an unchanged zoom does not force another event.

The chosen logical axes stay integral at all tested zooms. Physical pointer
delivery, cross-display changes, fractional viewport rounding and glyph
quality require separate checks. See [the optional .26 viewport work](../../docs/mac-exact-viewport26.md).

On the isolated branch based on fd57f59 the sandbox trial failed at window
creation (IOSurface listener error, line 22). The serial desktop run above
passed with WindowServer access. Both runs used the same source manifest.
