# Web composition (Blood 0.0.26)

[#246](https://github.com/pyro-swift/vein-ui/issues/246) isolates the row heat tint flicker to Blood's WebGPU/Canvas 2D band handoff. A translucent quad over an opaque background changed color when an unrelated text run moved from band 1 to band 0. The stock .26 renderer draws through an sRGB texture view but declares the canvas encoded-premultiplied. Applying the sRGB transfer to already premultiplied linear RGB can produce encoded RGB above alpha, and direct GPU blending and Canvas 2D composition use different spaces.

The optional Web stage targets the browser canvas's encoded sRGB storage throughout. Its three Web fragment entry points unpremultiply the existing linear ABI color, encode straight RGB, then premultiply and quantize to the existing eight-bit presentation target. This keeps GPU shapes, clips and draw ordering, with no additional texture, pass, buffer or renderer. Native entry points retain their linear behavior; native stage scripts are unchanged. This intentionally replaces the old linear GPU-only blend result with the existing Canvas 2D reference on Web. At eight-bit boundaries, grouped translucent layers can differ by a rounding code value.

## Local evidence

At the reported pixel (background #fdfdfd, fill #f51e46 at alpha 0.0896):

| Renderer | Direct | Interleaved |
| --- | --- | --- |
| Pristine Blood .26 WebGPU | 252, 243, 243 | 255, 234, 246 |
| Staged WebGPU | 252, 233, 236 | 252, 233, 236 |
| Existing Canvas 2D | 252, 233, 236 | 252, 233, 236 |

The browser fixture covers the exact report, a second tint, opaque and zero-alpha colors, half-alpha, transparency over black/white, and a three-layer stack. It runs genuine WebGPU and Canvas 2D, repeated direct/interleaved routes. In the stack, grouping differed by at most one channel code value; single-layer cases were byte-identical across routes. Opaque colors and transparent source-over remained correct. The existing triangle fixture also passes WebGPU/Canvas 2D at DPR 1/1.25/2, adapter rejection, device retirement and reload, clips, strokes, label ordering and shared triangle edges (new Web blue 128 rather than old GPU 188). Web image planes are not implemented in this pipeline; there is no new image support claim.

The actual E01 process-monitor Web build replay on macOS Chrome retained the same unselected row tints over repeated scroll down/up at fixed data. This is browser-composed evidence, not physical display or Android qualification.

## Stage and reproduce

After the existing Web backing-scale stage, call on a disposable exact .26 source archive:

```sh
scripts/test-stage-blood26-web-composition.sh "$WS"
scripts/stage-blood26-web-composition.sh "$WS"
(cd "$WS" && node pkg/ui/web/js/abi_check.js && node pkg/ui/web/js/window_render_test.js)
```

Pass `--font-set` to both stage commands for the optional registered-font preimage. Both variants reject tampering and nested Git checkout mutation. Copy staged `pkg/ui/web/js/render.js` and `pkg/ui/linux/shaders.wgsl.inc` to the local Web site's `render.js` and `ui.wgsl`; other assets are unchanged. The browser regression requires only these two files and `abi.js`. Use a disposable site, not a published artifact:

```sh
PLAYWRIGHT_MODULE=playwright-core node fixtures/web-composition26/pixels.cjs "$SITE"
WEB_COMPOSITION=1 CHROME="$CHROME_PATH" node fixtures/web-triangle26/smoke.cjs "$TRIANGLE_SITE"
```

The first command runs RED on pristine .26 and GREEN after staging. The second uses the existing compiled triangle fixture with the two staged Web files. Retire the compatibility stage once upstream implements equivalent composition.
