# Registered font roles on Blood 0.0.26

[Issue #233](https://github.com/pyro-swift/vein-ui/issues/233) qualifies one optional registered-font profile on native macOS and Chrome. The engine does not choose a product's typography roles. The existing native `Window.font` and `Window.font_features` register fonts on an owned window; ordinary `ui.Font.sized(size, slot)` selects a successful registration. Use stock roles when a profile is not available.

The pinned Inter and IBM Plex Mono assets and their OFL licenses are under [the fixture](../fixtures/font-roles26/fonts/SOURCE.md). They are used for qualification, not loaded by the stock renderer. Inter supports a weight axis; CoreText enumerates the first file descriptor as thin (100), even though the axis default is 400. The optional Mac stage explicitly applies the requested 0/1/2/3 → 400/500/600/700 variation and checks the resulting axis. CoreText may omit a default-valued axis. Static files and stock system faces retain their original paths. Existing registration invalidates the face, width and glyph caches; failure resets that slot to the system face. The owner must call Scene.invalidate before painting after a font change, in the same turn. A plain Hug scene otherwise remained Idle after a failed rebind despite the new fontset revision; automatic scheduler qualification remains open under #174.

On the owner thread, change the registration, select the requested slot only if registration succeeded, then invalidate before the next step:

```blood
let ok = window.font(16u8, local_font_path, 0u8)
let face = if ok { 16u8 } else { ui.FACE_REGULAR }
scene.invalidate()
// Draw with face and the normal step_host_with on the next accepted frame.
```

Never bind a font during each draw.

## Browser

Use `start({ fonts })` on the measured Web host. A consumer's entry may set `data-auto-start="false"` on the surface and call `start` explicitly. The returned function closes the owner, including its fonts.

```js
import { start } from './host.js'
const stop = await start({ fonts: [
  { face: 16, url: 'InterVariable.ttf', weight: 400, range: [100, 900] },
  { face: 17, url: 'InterVariable.ttf', weight: 500, range: [100, 900] },
  { face: 18, url: 'IBMPlexMono-Regular.ttf', weight: 400 },
  { face: 19, url: 'IBMPlexMono-Regular.ttf', weight: 400 },
] })
```

Choose the logical roles in the consumer. Same-origin sources with equal URL/range share a loaded FontFace. All fonts load before the first frame or any profile font registration; a failed load refuses the profile. Owner close removes the registered CSS faces. A different profile requires closing and reopening the surface, so no old measurement survives a swap. Registered font measurement and paint use the same family/weight/size string and retained system fallback. Browser numeric role 19 uses the measured mono fallback, not a claim of proportional OpenType tnum support. The native witness selects Inter tnum on its numeric slot.

On a registered browser face only, a run whose ink protrudes beyond its advance reserves the actual horizontal ink extent rounded outward to logical pixels. Paint positions the ink within that allocation. Its alphabetic baseline is centered using the font-box ascent and descent that layout measured, independent of changing strings and without a device-pixel snap. The original run and ancestor clips remain authoritative; an undersized fixed box still clips. A tightly allocated line may clip a small antialias fringe from a hinted glyph even when its measured ink fits. The host fallback focus ring stays at the button boundary rather than covering tight labels; an engine-owned focus shape still takes precedence. Stock glyph measurement and the frame/import ABI remain unchanged. Tracking, arbitrary variation axes, editor glyph shaping, rich wrapping, dynamically changing OS fonts, physical mobile devices and non-Mac native hosts are not qualified here.

## Reproduce

With the exact official Blood release, the two optional font stages apply after their native or Web predecessors:

```sh
scripts/font-roles26.sh /path/to/Blood-v0.0.26-pin
```

The runner requires local arm64 macOS Metal, Chrome, Node, Clang, wasm-ld and Playwright. It builds an owned native headless window and the same Blood view for WebGPU and Canvas; it also compares raw tight and wide text ink at DPR 1, 1.25 and 2. No global font installation or new shaper is needed. No device scanout, public release or complete #174 qualification is implied.

## Measurements

At 18 pt: native Inter regular/medium 79.6113/80.7883 points for MmmmW, browser 79.61125/80.78825. Native Inter tnum gives equal advances 68.5810 for 11.11% and 88.88%; browser Plex Mono fallback gives equal advances 64.79993. Code and mixed Latin/CJK/emoji labels render from the pinned local fonts and system fallback. The browser fixture checks delayed loading, failed load, owner teardown, actual painted font, numeric update, accepted box, undersized clipping and adjacent-label separation.

Native raw tight versus wide ink: five of six scale/label combinations match exactly; 1x jÅ differs by one AA sample of 1/255 alpha. Browser raw ink is compared within its measured allocation, including protruding jÅ and mixed-label bearings; the test also requires no pixels beyond the accepted run. OS fallback may differ between the native and browser renderers. No cross-host AA or pixel equivalence is claimed.
