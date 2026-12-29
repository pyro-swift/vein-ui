# Controlled wheel hover

Blood 0.0.26's model-owned ListAt wheel handler can rebuild rows without marking its own scroll offset. A stationary mouse then leaves hover on the previous row.

This opt-in stage uses the existing accepted hover repick for a handled nonzero wheel message on the next existing layout. It does not move the pointer, synthesize input, force layout or repaint a no-op. Drag/capture, non-hovering touch and cancel are excluded. Remove the stage once an upstream fix is verified.

Run the stage on a disposable archive after the relevant existing stages:

- Portable native: stage-blood26-controlled-hover.sh WORKSPACE
- Measured Web (including either font profile): stage-blood26-controlled-hover.sh WORKSPACE --web
- Pristine 0.0.26 reproduction: stage-blood26-controlled-hover.sh WORKSPACE --stock

The portable and Web preimages are different because Web measured text changes step.blood. Exact hashes reject any other source. Do not apply before the corresponding host/profile stages or directly to a checkout.

For the native gate, copy controlled_wheel_repick_tests.blood into WORKSPACE/pkg/ui/routing and run the verified 0.0.26 compiler's native tests for that file. The original package is RED on retained-row hover; the staged package must pass all four. A clamp emits the same existing model message without extra paint. Touch, held release and cancel cannot activate a recycled row.

The actual Kit E01 browser reproducer is tracked in [Kit #170](https://github.com/pyro-swift/vein-ui-kit/issues/170) and [Vein #247](https://github.com/pyro-swift/vein-ui/issues/247).
