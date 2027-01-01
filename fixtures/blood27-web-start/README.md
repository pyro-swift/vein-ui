# Web startup research (#299)

Build with `scripts/web-blood27.sh "$pin27"` (the historical 0.0.27 profile).
Set CHROME to a local Chrome executable and PLAYWRIGHT_MODULE to Playwright.
Pass the printed evidence directory to the original browser probe:

```sh
node fixtures/blood27-web-start/start.cjs "$WEB_EVIDENCE"
```

The probe verifies the build manifests, serves the verified stage modules on
loopback, forces Canvas 2D and observes text drawing and accessibility
controls. It uses the existing host lifecycle; it never opens another Wasm
instance or runs its own frame loop. A controlled exception in fillText
refuses the matching text draw.

## Recorded baseline

The earlier 15-case replay used Blood `635fdfc3b31d20361847ba01d5da6d3fd8193937`,
Vein research revision `472bd2b93c481a21550b6a0a8786951eb90fb0c3`,
macOS arm64, Node 22.23.2 and headless Chrome 159.0.8154.113. The historical
manifest SHA-256 was
`543f09f61d5b4d05a749e2b8ff312571c0fafad6b92b826fff6cf48baf5b41f9`.
The original probe is preserved unchanged. The fresh replay below reproduced
these observations.

| Case | Stock and web (same counter Wasm) | web-font |
| --- | --- | --- |
| Positive control | Auto-start; click changes Count 0 to Count 1 | Registered face draws with BloodFace; click changes 11.11% to 88.88% |
| Explicit start | Proposed seed ignored; starts at Count 0 | Starts at 11.11% |
| Zero width | Start resolves; no drawing until resize | Same |
| First draw refused | Start resolves despite error; no remaining controls | Same, registered faces removed |
| Later draw refused | Count 1 observed on recovery resize, not during refusal | 88.88% drawn on recovery |
| Missing font | Not applicable | Real HTTP 404 rejects before painting |

Double teardown and restart restored the default model and cleared generated
overlays, controls and installed faces. These observations do not count
individual resource releases or establish display timing. A synthetic altered
host file also failed the probe's input integrity assertion before Chrome
launched.

## Fresh replay

Vein `ee47770b42461ae73575dfb9d40f678f3f941998`, same Blood source and
platform, Node and Chrome versions as above. Current profile manifest:
`a0077b72fe37c76fcb1269e593af6a61d273ac261a3acf95c265fd57892c058f`.
The builder passed 49 pristine and 54 native fixture checks, verified
all imports and preserved the stock/web/web-font whole-UI digests. All
15 browser cases matched, including the intentional missing-font failure
and first paint refusal. The three output manifests verified every asset.

SHA-256 of the actual host, loader and Wasm used in that replay:

```text
triangles
860f07db5897b352caf47b8e1ea56776effde688615cb924f0cf52e31eacbe49  host.js
d8ceab26aa784ffce44fa2df7cdb8811f7628ef48cda073204a3cfb433a1f61e  window.js
8df8198a4152465fe6eb7202b3f05bd812081e577ba9d29580623fcd636ea61f  surface.wasm
patched
fe7477ea9de1f5ffe238efc89b95ec93f396d233088ec33b36cd30f7ca1cf251  host.js
bfe2dc4fe86bf698eb2ee20a867b16e829eb263271f8cf599fe6d060897540ed  window.js
8df8198a4152465fe6eb7202b3f05bd812081e577ba9d29580623fcd636ea61f  surface.wasm
fonts
388a67f58a2dfcc0fde2eb5e3cc3b8bd834b4cc3ddc0d8aaf52b9f44b8bd3e01  host.js
accf71e8bc1378aeb0bcc486f84d1efc3a128d23b9e586a541247e0aa7a33567  window.js
ff8718d870d6df12e5f3572932026ac1e1f74d4e7b0ddcc16bb8302ab636249b  surface.wasm
```

The optional choices profiles are separate leaves and are not tested here.

## Research decisions

- Local allocation: [reuse planned grid and wrapping flow](https://github.com/pyro-swift/vein-ui/commit/92708b20d1130ae3526e2bacff7d8f45ed8fb159)
  for common track minima and unequal intrinsic labels. The Stable replay
  checks actual/reserved height, focus and single activation.
- Intrinsic panels: [use a root anchored panel](https://github.com/pyro-swift/vein-ui/commit/bb38b175e03b3003362bad24ce53a8b451033343)
  rather than a short inline parent. The Stable replay checks content height,
  edge flips, semantic clipping, dismissal and stale picks. Both layout
  replays use logical OutlineText geometry and synthetic input.
- Web lifecycle: reuse ordinary startup, font registration and normal
  teardown. Extend Vein for per-mount initial state and accepted-state
  publication (#303). The pinned preview initializes Model {}; start
  does not read the deliberately unsupported initialState or onState
  options. openWindow can create a caller-driven surface. Calling it
  separately cannot observe the surface already owned by start. A resolved
  start promise cannot distinguish deferred mounting or refused first paint
  from an accepted frame.

Keep #303 open for independent ordinary and optional-font profile checks on
both browser backends, including cancellation during in-flight startup,
per-mount font selection, rejected and accepted state changes, and exact
cleanup counts. Roll back by using the original host and matching Wasm
together. No runtime or default profile change is required by this research.
