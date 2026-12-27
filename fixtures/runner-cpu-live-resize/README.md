# Runner CPU Live-Resize Regression (`#187`)

Covers the `#187` 300→280 `CPU_LOCAL_PRESENT_REFUSED` (`status=3`) fix, safe minimum logical size (`64x64` via `WM_GETMINMAXINFO` / `set_logical_size` / sub-minimum refusal), transient `0x0` non-fatal visual suppression with fail-closed input routing (`front_sequence=0`, `UI_CPU_HOST_MISMATCH`, `routes=0`), and modal `live_relayout_cb` reflow on `reads_viewport` scenes (`patches/blood-v0.0.22-live-resize.patch`):

- `portable_tests.blood`: portable headless `LiveRelayoutPool` / `ui.live_relayout_dispatch` regression covering monotonic shrink `950..320, 300, 280, 200, 64`, repeated modal enter/exit, transient `0x0`, and `1x`/`1.25x`/`2x` fractional/retina backing scales.
- `main.blood` + `native.c`: owned `ui.app.Runner` Windows CPU tracer fixture invoked by `scripts/win-cpu-runner.ps1` across `950..280..64..950`, `1x`/`1.25x`/`2x`, repeated `WM_ENTERSIZEMOVE`/`WM_SIZE`/`WM_EXITSIZEMOVE`, sub-minimum `20x20`, and transient `0x0`.

**Partial #187 coverage.** The parked callback reflows the retained declaration at each size and clears pointer and keyboard routes. The application model and draw callback are available again after polling returns. Viewport-dependent branches and generated labels therefore rebuild on the next Runner step. These programmatic tests do not establish breakpoint changes during a physical drag.
