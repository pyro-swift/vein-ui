# Browser presentation authority

This paired opt-in carries the native modal scope from
[#402](https://github.com/pyro-swift/vein-ui/issues/402), the ordinary action
reveal from [#407](https://github.com/pyro-swift/vein-ui/issues/407), preferred
fit from [#411](https://github.com/pyro-swift/vein-ui/issues/411), and the
browser presentation-gap guard from
[#412](https://github.com/pyro-swift/vein-ui/issues/412). It does not add a
wire ABI, a second focus order or synthetic hit targets.

The two profiles are:

| Profile | Exact UI SHA256 |
|---|---|
| `web-common-roles-groups-anchor-flow-action-reveal-hidden-action-reveal-modal-authority-preferred-fit` | `42345067903784363b3854380537a7edca47ca487980383ad9fd7a073a6a08ed` |
| `web-font-common-roles-groups-anchor-flow-action-reveal-hidden-action-reveal-modal-authority-preferred-fit` | `bcc08e5106ef3139361384cb01000c9e8905d44c8371f24ae6299c8169dd29c7` |

Both extend the existing hidden-action profiles. The modal authority rebase
only relocates one route-filter hunk's context after the hidden-action
scan; hidden field/press candidates remain unavailable inside overlays.
The existing explicit nonmodal dialog policy is reused, and preferred fit
is the final patch. Previously qualified profile inputs remain unchanged.

## Reproduction

```sh
scripts/web-modal-authority27.sh "$pin27" /path/to/new-evidence
```

The optional third argument selects comma-separated cases
(`modal,hidden,lifecycle,preferred`); omit it for all. The script owns
and reclaims its disposable compiler stage, uses one exact warm workspace
and links a distinct Wasm for each fixture. Ordinary and registered hosts
share that fixture's Wasm; the only peer source differences are three
checked JS host modules. Evidence includes the fixture binder and IR
digests, Wasm, exact host assets and browser logs.

## Why a post-step refusal must quiesce input

The Wasm surface can have published logical input routes before its JS
paint and semantic sync succeed. When the persistent paint fault is
injected, an independently measured modal button coordinate is not a
visible or accessible control of the **accepted** frame. In the old
candidate, real mouse move, Down and Up all failed paint: accepted serial
remained 3, failure count reached 4, and DOM/AX still exposed the old base.
On clearing the fault, an unrelated Move accepted serial 4 with
`Modal action 1`: an unpresented action had already been delivered.

A one-shot rejection alone is not this proof. A later pointer move or
focus-out may paint and accept the new frame before the next input.

The host now marks a presentation gap after a rejected step. It cancels
its old capture, quiesces existing native editors and blocks semantic input,
including stale key, focus, editor and pointer actions. An input may
request a recovery repaint but is not replayed. A real resize or idle
repaint can still recover the committed model. A released capture's
existing Cancel path is drained once before repaint; rejected gestures
cannot deliver an old Up across recovery. The normal successful sync
restores declared editor access and clears the stale error. This is not a
rollback of the action that caused the rejected candidate. The existing
startup rejection, terminal trap, device loss and accepted interleaved
repaint paths remain distinct.

## Mounted browser evidence

Actual Chromium 159 ran the same four cases across the ordinary and
registered dependency profiles, Canvas 2D and WebGPU:

- **Modal:** 12/12 healthy journeys (explicit nonmodal and modal policy
  with/without a geometric blocker), plus 12/12 rejection and recovery
  journeys. The persistent sequence leaves the previous accepted serial
  and DOM/AX in place, and recovery presents `Modal action 0`, not a
  hidden activation. Rejected resize, stale key repeat/edit/blur, two
  split-gesture orders, real browser IME cancellation, fresh post-recovery
  activation and stop/restart all passed.
- **Hidden action:** the independent
  [nested witness](../web-hidden-action-reveal27/README.md) passed 28/28
  (12 prior journeys, four fault controls and twelve nested cases).
  Both nested scroll ancestors moved exactly 54 and 62 points in the
  admissible specimen; disabled and impossible destinations were not
  revealed. One-shot recovery clears its error; persistent rejection
  does not publish the proxy or activate it.
- **Lifecycle:** the existing Count fixture's strict later rejection and
  resize/restart check passed 4/4. Accepted state remains Count 7 until
  Count 8 is successfully repainted, then restart independently accepts
  Count 11. The ordinary measured host uses explicit system faces in this
  scoped replay, while the registered host still uses its two genuine
  registered fonts. Both intentional ordinary unregistered-face startup
  controls remain rejected and cleanly released.
- **Preferred fit:** the shared
  [View declaration](../web-preferred-fit27/README.md) passed four genuine
  resize roundtrips, four measured preference controls and four hard-minimum
  controls. Actual rendered pixels and input agree with equal allocated
  tracks, including the last partial row.

The two existing JS host regression suites passed on the exact profiles.
These receipts concern browser-composed surfaces, not physical display
scanout or native platform accessibility. They do not qualify unrelated
dialog naming/trigger relationships or every renderer/device failure.
