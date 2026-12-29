# Web backing scale (Blood 0.0.26)

[#240](https://github.com/pyro-swift/vein-ui/issues/240) restores live backing resolution without changing the accepted logical frame. This is a separate compatibility patch after measured text and triangle AA, with exact stock and optional registered-font preimages.

Page zoom and display scale use the browser DPR. Compositor pinch keeps the same logical viewport and multiplies DPR by `visualViewport.scale` once, with quarter-step quantization during the gesture. Resolution media-query changes re-arm the query. Visual viewport events coalesce to a requested frame; unchanged scale, pinch pan and keyboard viewport changes do not redraw. Hidden surfaces defer scale work until visible. Pure scale changes repaint the last accepted frame, preserving existing CSS hit targets, focus, selection and pointer ownership. Logical resize continues through the existing resize event.

Backing dimensions use WebGPU's device limit, or a conservative 8192-pixel Canvas 2D side when no query is available. The aggregate nominal RGBA8 backing-plane budget is 128 MiB (33,554,432 pixels), enough for four 3840×2160 canvases. Large surfaces or extreme pinch reduce the requested raster scale to fit both dimension and pixel limits, including rounded endpoints. The host marks a capped backing on `#surface[data-backing-scale-limited="true"]`. The budget is not a measurement of GPU residency or total browser memory. No new renderer or font dependency.

## Reproduce

Run `scripts/web-triangles26.sh <Blood .26 pin>` and use its printed patched site:

```sh
node fixtures/web-triangle26/zoom.cjs "$OUT/patched"
node fixtures/web-triangle26/smoke.cjs "$OUT/patched"
```

The host stage also accepts `--font-set` after the optional registered-font stage. Both preimage and postimage manifests are checked. The stage test refuses tampered files and nested Git checkouts without modifying them.

Chrome hardware WebGPU on macOS and Canvas 2D (including intentional adapter rejection) run transitions at 100, 125, 150 and 200 percent. Actual backing pixels and CSS geometry are inspected, and the dynamic DPR raster is compared to a fresh equal-resolution render. Input remains on the same focused Count action; accepted logical step count does not advance on scale-only transitions. Same-scale viewport events, teardown and cancellation of pending scale work are checked. CDP device-metrics emulates the page-zoom geometry; a compositor frame is requested to deliver Chromium's actual media-query event. Compositor pinch uses CDP page-scale emulation, not physical phone or trackpad input.

The downstream Kit consumer separately exercises its actual icon, label, selected row and registered-font menu. Native application UI scaling and physical cross-display transitions remain under #76 and #77. Retire this stage once upstream provides equivalent live backing behavior.
