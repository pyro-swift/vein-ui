# Optional Web text measurement (Blood 0.0.26)

Vein [#174](https://github.com/pyro-swift/vein-ui/issues/174) includes the Web single-line geometry problem: the default Web surface uses a deterministic OutlineText approximation, while both browser painters use proportional CSS fonts. The same run can therefore be narrower than its text. The optional measured path uses Blood's existing HostText layout operations and the actual browser font mapping.

Apply after the existing portable and Web triangle stages, to a disposable source archive:

```sh
scripts/stage-blood26-web-measured-text.sh "$WORKSPACE"
node fixtures/web-measured-text26/bridge-test.mjs "$WORKSPACE"
node "$WORKSPACE/pkg/ui/web/js/window_render_test.js"
```

A Web consumer must enable FFI for ui.web and explicitly provide ui.web.BrowserTextHost and ui.web.BrowserTextProbe around Surface.step_measured_with. Its linker allowlist is exactly blood_web_measure_text_v1 and blood_web_font_metrics_v1 (env functions). The JS host compiles and checks imports before instantiation: the original zero-import module or exactly that pair is accepted. An invalid pair cannot run a start function. The frame ABI, native host, legacy Surface.step_with and browser paint path are otherwise unchanged.

The measuring canvas is private to the surface and created only on first measurement. It uses the same stock CSS font mapping and 1/64 logical-point encoding as the painter, independently of device pixel ratio. The bridge strictly validates UTF-8, memory spans, metric shape, supported stock font roles and finite dimensions. No new font or global cache is introduced. Custom roles, font features and nonempty zero-advance spans are outside this opt-in path; the latter are explicitly refused because the existing HostText contract interprets zero as a failed live-host measurement. This is layout-time HostText measurement. Declaration-time View.measure_text continues using the headless fallback. Complex inline wrapping, glyph overhang, editor shaping and arbitrary Unicode coverage need separate qualification.

Mac Chrome native browser evidence with the Kit Gallery Playground and Tiles recipes: CPU advance/box 26.9204 points (old box 21), 38% 28.2534 (old 21), Memory 49.3975 (old 42), Browse Themes 96.3638 (old 91), Done 31.8335 (old 28). WebGPU and forced Canvas 2D produce the measured widths. The same-theme controls were clicked through to the editor in both renderer paths. This qualifies the observed static Gallery labels, not native typography, physical mobile devices or general rich text. No renderer switch or padding adjustment is needed to correct the original mismatch.
