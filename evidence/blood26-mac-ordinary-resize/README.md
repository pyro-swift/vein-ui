# Blood 0.0.26 ordinary Mac Runner resize

Refs #187, #192 and #201. Tested the stock Mac Metal host (portable compatibility stage only, no native renderer or receipt overlay) with the official Blood 0.0.26 toolchain.

- Vein base: `3558ffb91e258baab872b18f27681a2a582691f1`
- Blood source: `5e39bf1df33b6f948a10ad29dc8060682bf0233d`
- Compiler SHA-256: `24396022cdd65d8bbf61c8f4d4e3e091847107a4add767a15f679929cf5aef7b`
- Fixture SHA-256: `37547bef569ec9924e0d51f09bb75f060e897b7c6d6009b5155fa0c0a78ebaef`
- Native test: 1/1 passed. The fixture tests 15 widths at 1x and 2x: 950, 920, 900, 850, 760, 730, 560, 460, 320, 300, 280, 200, 64, 301 and 951 logical pixels, with height 181.

Each resize synchronizes the actual native headless backing and the Runner's documented programmatic resize viewport helper. The declaration branches at 300pt. Pixel readback verifies the marker is painted at the new geometry, not just a layout result. At 280pt a real wrapped 12pt label has greater measured height and nonblank ink in both halves of its bounds. The window never has a display and the fixture emits no user input. An earlier attempt without the Runner's explicit wake timed out; this fixture uses normal wake and zero idle wait.

Run `scripts/mac-ordinary-resize.sh <pin>` on macOS arm64. Use only a disposable staged workspace.

## Remaining native CPU gates

The historical .22 exact C resize and raster equivalence gates still pass: 1,536 frames at 1x, 1.25x and 2x, stale authority zero on invalid backing. Those are not .26 native CPU evidence. Windows CPU tracer, live resize and interactive input patches remain bound to .22; current Aortask Windows uses its selected hardware D3D11 profile. Do not replay the old patch stack on .26 or silently enable CPU rendering.

Stock .26 `can_live_relayout` excludes viewport-reading declarations. The historical parked callback reflows the retained declaration but rebuilds viewport-dependent branches only after polling returns. Neither this programmatic test nor the historical callback proves responsive branches during physical drag. The optional .26 Metal receipt tracer has separate owned window evidence.

#187 remains open for ordinary CPU live modal reflow, exact current input retirement, and physical drag. #192 remains open for opt-in Windows CPU current-painted-frame input, including posted and physical evidence on the same current artifact. No renderer default, product, or hosted CI change.
