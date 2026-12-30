# Web composite navigation keys (Blood 0.0.26)

[Issue #254](https://github.com/pyro-swift/vein-ui/issues/254) tracks the missing browser translation for focus-owned navigation. Stock `ui.engine.mac_key` already decodes arrows (63232–63235), Home (63273) and End (63275). `host.js` forwards Enter, Escape and characters but not those navigation keys. Blood dev `35a008b5d15094732f9b26a50ba5ee25aaab67ca` was also checked.

The optional host stage maps only unmodified navigation keys on an accepted, currently focused base Group/Grid/List control. Native text editing, IME, ordinary buttons, Tab and PageUp/PageDown retain their existing routes. A removed, disabled, replaced, stale or modal-inert owner does not admit keys. This uses the existing EV_KEY path and does not change the ABI. It also preserves the Kit's previous overlay-button vertical arrow shim so consuming this stage replaces, rather than stacks with, that shim.

Apply to a disposable Blood workspace after the existing Web stages; use `--font-set` if the optional font-set stage was selected. Both profiles pin exact host and test pre/post images.

```sh
scripts/test-stage-blood26-web-composite-keys.sh "$WS" [--font-set]
scripts/stage-blood26-web-composite-keys.sh "$WS" [--font-set]
node "$WS/pkg/ui/web/js/window_render_test.js"
```

The focused test is RED on the original host and GREEN on both staged profiles. Stage tests refuse modified preimages and nested Git checkouts. The consumer witness uses the same native Key-value explorer model in WebAssembly: actual ArrowDown/Up, Home/End, continuous wheel, jump, sort/filter, editing/caret, stale held pointer after resize, and compact detail on local Canvas 2D and hardware WebGPU. This stage is a bounded compatibility change, not a claim of complete Web accessibility conformance or physical browser qualification.
