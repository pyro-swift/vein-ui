# Browser input and composition on Blood 0.0.26

Run `scripts/web-input26.sh <pin26>` on macOS arm64 with Chrome,
Playwright Core, clang and wasm-ld available. CHROME, PLAYWRIGHT_MODULE,
WASM_CLANG and WASM_LD override the defaults.

The baseline includes font registration, backing scale and Web composition
but neither input patch. The script compares every served asset digest
except host.js across all three stages. The [consumer](../../fixtures/web-input26/view.blood)
has one focusable region and a regular button. Tab grants focus. The
six directional and boundary keys each select a distinct record marker.
Shift+Down leaves the marker unchanged. Each step is checked in exported
Wasm text and at the step_surface boundary in both browser renderers.

The original host delivers no navigation and reports zero pointer
modifiers. Adding composite keys fixes navigation only. Adding pointer
modifiers preserves the same coordinates and also forwards Shift on
press, Alt on movement and Ctrl on release. The trace records kind,
modifier bits and the two event arguments in ABI order. These are
headless Chromium events. Hardware GPU, IME and physical keyboard
behavior require separate evidence.

The [composition replay](composition.json) uses the same render.js,
ABI and WGSL as these hosts. It compares direct and interleaved
translucent samples with the independent #246 pixel fixture.
