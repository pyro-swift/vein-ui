# Web pointer modifiers on Blood 0.0.26

Vein [#259](https://github.com/pyro-swift/vein-ui/issues/259) carries the
existing native HostEvent modifier ABI through the browser's primary
pointer down, move and up. It reads the event's Cmd, Shift, Alt and Ctrl
booleans, not a second modifier state. The stock host and Blood dev
`c62c3ca` sent zero bits. The keyboard, browser editor, wheel and cancellation
routes are unchanged. Invalid geometry is refused before suppressing the
native default.

Apply after the existing Web composite navigation stage (#254), to a
disposable exact stock or font-set workspace:

```sh
scripts/stage-blood26-web-pointer-modifiers.sh "$STAGED"
# Use --font-set for the optional registered-font path.
(cd "$STAGED/pkg/ui/web/js" && node window_render_test.js)
```

The existing exact capture/fallback harness fails before the change:
expected modifiers [15, 2, 8], received [0, 0, 0]. Both final stock and font
preimages pass the whole host suite. Normal capture changes from Shift to
Cmd+Alt to no modifiers; fallback capture forwards all bits, then Shift,
then Ctrl exactly once. Existing cancel, blur, nonprimary, wrong-ID, input,
overlay and keyboard checks stay intact. Invalid geometry and native input
do not prevent defaults. The stage refuses a checkout, repeat and digest
mismatch. The stock ABI checker passes.

An isolated E04 service explorer WASM A/B on macOS Chrome, with the same
WASM bytes and only this host stage added, reproduced a replaced selection
on Shift-click before the change. Hardware Apple Metal WebGPU and forced
Canvas 2D both retained the two-record selection after it. The consumer's
explicit Copy emitted two synthetic receipts across Logs/YAML; no clipboard
read or write was allowed. No physical-device or general browser input
qualification is implied. See Kit #173/#192 for full consumer gates.

Remove this carry when upstream forwards equivalent pointer events.
