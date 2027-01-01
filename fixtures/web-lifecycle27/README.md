# Optional Web lifecycle (#303)

Stage `web-hover-focus-choices-lifecycle` or
`web-font-hover-focus-choices-lifecycle` for a Blood 0.0.27 application.
The parent profiles and default toolchain remain unchanged.

Import the existing host before mounting and call start after creating the
surface, or set `data-auto-start="false"` on the surface before importing.
The ordinary no-options automatic startup is unchanged.

```js
const controller = new AbortController()
const stop = await start({
  initialState: 7,
  onState: value => showStatus(value),
  signal: controller.signal,
})
const outcome = await stop.ready
if (outcome !== 'accepted') stop()
```

Keep stop for normal unmount. Abort the controller if the application
closes while start is pending. Non-persisted pagehide follows the same
cancellation path; persisted pagehide does not retire the mount. Cancellation aborts pending Wasm, shader and registered-font fetches.
Already-running browser operations without cancellation support (for
example adapter acquisition and font decoding) must still settle before
cleanup and rejection with AbortError. Wait for that rejection before
remounting. Concurrent mounts on the same
DOM are not supported.

The optional application exports are `read_surface_initialize(handle,
value)` (boolean acceptance, called once before the initial step) and
`read_surface_state(handle)` (unsigned 32-bit snapshot after a step).
The reserved sentinel 0xffffffff signals read failure and is not an
allowed seed. No instance or handle is exposed to the JavaScript caller.
The scalar is application-owned state, not a route or font policy.
The measured host still registers fonts with the existing fonts option;
the application chooses an already registered face in its declaration.
A consumer that draws with a custom face without registering it fails;
the ordinary no-options control uses the non-font profile.

The returned teardown function has a ready promise. A deferred mount
stays pending until a usable viewport. First host paint and semantic
sync settle accepted; first runtime failure settles rejected; teardown
before a frame settles closed. Invalid seed and unavailable font reject
start itself. Ready never changes after settling.

Only the current accepted send publishes its snapshot, once per changed
value. Rejected paint publishes neither that value nor its semantic
update. Subsequent accepted resize can publish the retained model.
Observer errors are reported after acceptance. This is not a GPU
completion receipt, pixel rollback, or a transaction over model effects.

## Replay and rollback

```sh
scripts/web-blood27.sh "$pin27" --lifecycle
node fixtures/web-lifecycle27/browser.cjs "$WEB_EVIDENCE"
```

Use the local Chrome executable in CHROME and Playwright module in
PLAYWRIGHT_MODULE. The builder verifies the historical toolchain, stages
both exact profile trees and links the same model for each host. The
parent profile control uses identical Wasm bytes. The browser checks the
output manifests and selects the requested backend. It holds fetch responses to check late publication and separately holds
HTTP responses on the server to require cancellation before release. It
throws from label
painting for rejection controls; it does not edit the host or loader.

Rollback: restore both the matching parent host and Wasm application
directory. Drop the optional options, exports and ready check together.
The host still accepts the ordinary no-options startup; the parent
controls intentionally reproduce the missing state and early-close
behavior. No other profile needs to change.


## Observations

Base Vein `02663b1497cfa5cabaf5692d8635ef6b78b4200c`, Blood source
`635fdfc3b31d20361847ba01d5da6d3fd8193937`, macOS arm64, Node 22.23.2,
Chrome 159.0.8154.113. Profile manifest:
`4ea9ae6366fbe8b45b717cecfd8d9c6d71cc0ff189003f52b4a858757fc05852`.
All 67 prior profile definitions and patch digests match the base.
The verified build passed 49 pristine checks. The ordinary candidate has zero Wasm imports; the font candidate uses
exactly the existing measurement pair.
All 62 browser cases matched.

| Cases per backend | Result |
| --- | --- |
| Ordinary candidate (12) | Auto, invalid seed, first rejection, zero-size cancel, explicit, observer error, zero-size recovery, later rejection, delayed pagehide, persisted pagehide, early abort, held Wasm HTTP cancellation |
| Font candidate (15) | Same state and cancellation cases without ordinary auto; registered Inter/Plex selection, real missing font, delayed font close, held font HTTP cancellation and unsupported custom-face auto |
| Parent controls (4) | Ordinary and font seed ignored; late mounting after early pagehide |

The new hosts reject cancelled held HTTP requests while the server is still
withholding responses, and the server observes closed connections. The
negative controls retain the original late mounting behavior. Both font
slots are registered before first draw: seed 7 selects Inter, restart at
11 selects Plex. With no registration, custom-face auto-start reports
Unsupported web font. Real HTTP 404 is a distinct rejection.

On later draw refusal neither the state callback nor accessible label
published Count 8. A successful resize published it once. Coverage
counts one surface close per returned mount and one font-registration
close per registered mount even with repeated teardown. Accessible
controls, overlays and installed faces return to zero. The test does not
measure physical presentations, GPU completion or allocator retirements.
Cancellation during backend/device or font-decoding operations that cannot
be aborted is still bounded by those operations' completion, not by HTTP
cancellation. No downstream consumer adoption is claimed.

SHA-256 of verified host, render, loader and Wasm pairs:

```text
ordinary
810190ae642818fc41ec3198591b59842de969e540c33dd554701ad74ef1506b  host.js
a42a722058f615d19f6e98cb2fe04646c105a8ef6f8b56c9a5f597ea8d3901fe  render.js
35511b3643e4cc5e154f0b77c7e4c877760fed2b120ecd05a38b27a011e8b784  window.js
06f36322c4e550d525104fe356dbb5160512c98ca774a049bbbde01de5b35ad9  surface.wasm
ordinary-control
33df5454512a7f5ef5ae64a36fce511ba036caa3d10f8bee602cd0cc1ca533e6  host.js
cf07823f2929cf49d375ff03d0b1435f9e82cd41ba6194ebe907f224a3b8c1f6  render.js
8f3c2c709836591935f68ca43f5d276a55e2a01adf7e1d545ccf0106808aea1a  window.js
06f36322c4e550d525104fe356dbb5160512c98ca774a049bbbde01de5b35ad9  surface.wasm
fonts
c05f6268a52723cbc5d07f81c95b8ee4a2cf12e2b7f0ddd7ee9d2f208b32dc74  host.js
45ce424e909a626a9008ff3884d90ee5d5629f2934767700424a997a151910a2  render.js
a789747a243a64abcfaf57aec4f6d96e6aba00ed9b6c93730e57624070ffa2d2  window.js
5d726760f57b385281cc1bfa3c3ac589f35d202546a8e10ee37dd9ead7e8fb42  surface.wasm
fonts-control
ee0bd73df8463fd9a616e5f1a56a4b3d0063b2a6fc46d5501f28dba62a7efb80  host.js
e10193e718266a910c5804c7b1d336dccca34f9321633fc412b2a82d217be5af  render.js
1112cb69400f18758b2aef4150ca1d832447d700a755202cb9822b27bf7ccbae  window.js
5d726760f57b385281cc1bfa3c3ac589f35d202546a8e10ee37dd9ead7e8fb42  surface.wasm
```
