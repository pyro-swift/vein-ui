# CPU tracer with ordinary Runner (scoped proof)

The exact Vein CPU tracer patch (`bf2c82f`, Blood 0d07ddc source) already renders a normal owned `ui.app.Runner` window and runs the ordinary timer-driven update. The fixture reports native `CPU_PAINT_ACCEPTED` (status 2), a nonzero update count, and explicitly refused synthetic pointer-move posting (`EV_MOVE=3`). It does not enable input or invent a display receipt. It does not prove physical keyboard, pointer, accessibility, or normal product functionality.

Stage all pinned upstream `pkg` members, verify the reviewed CPU patch before/after hashes, add this fixture and a temporary workspace with `pkg/**` and `fixtures/runner-cpu-owned`, then compile `blood build runner_cpu_owned.main -o runner-cpu-owned.exe`. Run once with process-local `BLOOD_UI_CPU_TRACER=1` set before startup, a no-activate startup window, and a bounded supervisor; no actual pointer movement. `receipt.json` is the numeric result of the native Windows test, natural exit 0.

At the baseline revision, production promotion was blocked: native CPU packet acceptance is not paint acceptance. `Window.flush_with_flags` clears the pending submit and the live relayout code publishes logical routing independently of that native CPU status. `Runner.present_slot` can reveal when pending is clear. The ordinary CPU tracer's event queue allows only lifecycle events; relaxing that gate before a strict, matching current geometry/paint authority exists would allow actions on stale routes. Reuse the engine's typed authority model, not a separate app loop. Keep the CPU tracer opt-in and read-only until that contract and native input qualification are green.

## Current route regression (#192)

Run `pwsh -File scripts/win-cpu-runner.ps1 -ConfirmOwnedWindow` from an interactive Windows desktop. Omit the switch to build only. The earlier receipt describes the original fixture. The current fixture also resizes the window through the Runner slot. It requires paint status 2 followed by retired status 6 and zero pointer routes. The isolated Windows tracer advertises bit 15 to the matching pinned Runner. The read-only slot skips automatic publication in both ordinary and live relayout. GPU mode retains its original capability mask.

This is the negative test. A separate positive path still needs frame-bound native events, matching scale and owner, stale-event rejection, and real input before an interactive CPU mode can ship.
