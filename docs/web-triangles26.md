# Optional Web triangle host (Blood 0.0.26)

[Issue #226](https://github.com/pyro-swift/vein-ui/issues/226) restores ordinary solid triangles; [#228](https://github.com/pyro-swift/vein-ui/issues/228) admits known sharp-edge flags in the pinned Web host. Blood 0.0.26 exports TriInst from WASM but neither browser renderer paints them ([upstream #2360](https://github.com/anomalyco/blood/issues/2360)). This is an independent MIT-licensed compatibility patch, based on the existing Blood source and the historical #95 triangle path.

The WebGPU path uses Blood's existing WGSL triangle entry points and storage binding 8. The triangle pipeline is compiled during WebGPU startup; its storage buffer is allocated only when a frame contains triangles, grows within the device's limits, reuses its staging bytes, and follows the existing clip and band order. The Canvas 2D fallback uses the same solid triangle plane, clips and paint order. [#231](https://github.com/pyro-swift/vein-ui/issues/231) adds the native analytical edge-coverage rule to the WebGPU triangle shader: exterior soft edges antialias and flagged shared edges use top-left ownership. All-sharp faces retain their original raster geometry. Canvas 2D approximates ordinary, all-sharp and opaque mixed-edge solid faces using its existing path fill; translucent mixed-edge faces are refused. Both paths refuse malformed wire records, out-of-range and over-cap clip indexes (native 16,384 slots), unequal corner inks and unknown flags before painting. No application renderer or native UI source changes.

## Reproduce

On arm64 macOS with the exact official release archive and matching Blood source, installed Clang, wasm-ld, Node, Chrome and a local Playwright installation:

```sh
scripts/web-triangles26.sh /path/to/Blood-v0.0.26-pin
node fixtures/web-triangle26/smoke.cjs "$OUT/patched"
```

Use the printed evidence directory as `OUT`; `PLAYWRIGHT_MODULE` and `CHROME` can select installed tools. The command builds one unchanged view, runs its native-compiled headless test and the upstream JS tests, and stages stock and patched sites with the same WASM bytes. Test the stock site with the same smoke to reproduce the missing triangle pixels. The second command serves only loopback and can take an optional capture directory.

`scripts/stage-blood26-web-triangles.sh` is the standalone opt-in patch entry point for a disposable, exact 0.0.26 source archive. It checks all source and test hashes and refuses any enclosing Git worktree. Run `scripts/test-stage-blood26-web-triangles.sh /path/to/Blood-v0.0.26-pin` for the exact, tampered and nested-worktree checks. Do not apply it to installed Blood or a Git checkout, or to a new Blood version without requalification. The edge-coverage stage is separate: after the triangle and measured-text stages, run `scripts/stage-blood26-web-triangle-aa.sh` on the same disposable archive. `scripts/test-stage-blood26-web-triangle-aa.sh` verifies exact, tampered and nested-worktree cases against that post-text preimage. Neither the usual portable stage nor historical Web gates change.

## Evidence and scope

The fixture covers actual opaque triangles, glyph geometry, translucent ink, clipping, overlays, text/ordinary controls, pointer/keyboard focus, fractional DPR, resize, idle and teardown. A raw wire canary additionally tests band ordering, buffer growth, malformed input and supported clip/alpha behavior. Browser GPU selection is not proof until actual pixel checks pass. Timing includes navigation or pointer action through screenshot pixel readback, not isolated GPU scheduling. The logged buffer capacity is the sum of live `GPUBuffer.size` values, not GPU residency or browser process footprint.

Canvas 2D is approximate: the current Blood WebGPU attachment blends in linear light; Canvas 2D source-over differs on translucent colors. For 50%-alpha blue on black the observed blue channel was 188 in WebGPU and 128 in Canvas 2D, not equal pixels. The opaque interiors agree. All-sharp Area faces are supported on the tested hosts; the actual paired translucent geometry and a shifted fractional non-45-degree diagonal were compared at DPR 1/1.25/2. Each shifted-pair run checked 1,224 interior CSS screenshot pixels with maximum channel deviation 0 from that backend’s expected uniform fill. The opaque mixed-edge canary additionally checks solid interiors and intermediate edge coverage at DPR 1/1.25/2. WebGPU and Canvas 2D may differ at the outer antialiased edge and in alpha blending; no universal sharp-edge pixel equivalence, gradient qualification, generic image/media or native font parity, physical display/Android, full Kit support or public release is claimed. Reuse the existing upstream WebGPU and Canvas 2D paths, not a third backend.

Retire this patch after upstream #2360 supplies equivalent supported rendering and the same exact fixture passes without the overlay.
