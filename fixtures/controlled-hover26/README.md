# Controlled wheel hover

Blood 0.0.26's model-owned ListAt wheel handler can rebuild rows without marking its own scroll offset. A stationary mouse then leaves hover on the previous row.

This opt-in stage uses the existing accepted hover repick for a handled nonzero wheel message on the next existing layout. It does not move the pointer, synthesize input, force layout or repaint a no-op. Drag/capture, non-hovering touch and cancel are excluded. Remove the stage once an upstream fix is verified.

Run the stage on a disposable archive after the relevant existing stages:

- Portable native: stage-blood26-controlled-hover.sh WORKSPACE
- Measured Web (including either font profile): stage-blood26-controlled-hover.sh WORKSPACE --web
- Pristine 0.0.26 reproduction: stage-blood26-controlled-hover.sh WORKSPACE --stock

The portable and Web preimages are different because Web measured text changes step.blood. Exact hashes reject any other source. Do not apply before the corresponding host/profile stages or directly to a checkout.

For the native gate, copy controlled_wheel_repick_tests.blood into WORKSPACE/pkg/ui/routing and run the verified 0.0.26 compiler's native tests for that file. The original package is RED on retained-row hover; the staged package must pass all four. A clamp emits the same existing model message without extra paint. Touch, held release and cancel cannot activate a recycled row.


## Independent Web reproduction

Run `scripts/controlled-hover26.sh <pin26>` on macOS arm64 with Chrome,
Playwright Core, clang and wasm-ld. Set CHROME, PLAYWRIGHT_MODULE,
WASM_CLANG or WASM_LD for nonstandard locations. The two builds share
the measured Web stages and differ only by the wheel patch. Compare
[control and candidate traces](../../evidence/controlled-hover-247/).

The same two 40-point rows start with the pointer over the lower row.
Scrolling advances one record and applies a half-point vertical offset.
The old lower row moves to the top. A second wheel clamps at the end,
then the reverse wheel restores the original pair. The unpatched upper
row incorrectly retains the dark hover after the first wheel. The next
wheel corrects it and the reverse wheel loses hover entirely. The patched
lower row stays dark through all three events. The tracer checks actual
compositor pixels, exported Wasm labels, no clicks and a constant pointer
move count on WebGPU and Canvas 2D at DPR 1, 1.25 and 2. This is a
headless browser result with no physical GPU or device claim.
The separate four native tests use FakeShell and cover touch, capture,
cancel and idle. No application or external component package is loaded.
