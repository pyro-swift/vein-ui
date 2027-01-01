# Full field reveal on Web (Blood 0.0.27)

Run from the repository root:

```sh
PLAYWRIGHT_MODULE=/path/to/playwright-core CHROME=/path/to/chromium \
  scripts/web-full-reveal27.sh "$pin27"
```

The gate stages both exact profiles after the pristine controls, checks their
compiler inputs, uses one measured Wasm artifact, and runs separate host binders.
It reclaims its private toolchain, databases and sites on exit. Stream its output
to a separate log if needed.

A newly appended field requests focus with `Cmds.focus`. The same bounded
confirmed-route and Scroll reveal from the native profile admits that field, even
if wholly clipped. The browser does not expose it as a hidden pointer hit or
add another traversal order. For ordinary Tab traversal, the accepted Scene
can nominate a non-wrapping, otherwise unreachable next destination. The host
hands only that direction to the existing key route; visible and outside
navigation stay with the browser.

## Exact profiles

| Profile | UI SHA256 |
|---|---|
| `web-common-roles-editable-full-reveal` | `0265acb27c5d14d0c51d216d25c3aca238fdd9cd0ed2699ff411652fef27b780` |
| `web-font-common-roles-editable-full-reveal` | `e2fbfd2aa66ece829f7356be5f0f60c325587aa8a4fc9a612ed8a5e07a5a55fd` |

Each extends the exact corresponding editable profile with the locked
`full-field-reveal` patch and the same `web-full-field-reveal` patch
(SHA256 `3de7ddbe3cd0dc4f42f5985b0f4fc404ac004ee7c5fb2d0019806cf952e5ed40`).
All previous profile definitions and native postimages stay unchanged.
The optional flags 128/256 travel through the existing unsigned 32-bit flags
word; the frame ABI version, size, stride, imports and owner exports are
unchanged. They are not wakeup flags. Both mixed ordinary host/Wasm pairs
were tested in Chrome: insertion and text editing still worked, the frame ABI
was accepted, and wholly clipped Tab retained its prior unsupported behavior
(exit to the external After button). Neither side requires the optional flags
to read the other side.

## Evidence and limits

On the exact editable ordinary parent with the shared full-field patch applied
but no Web handoff, explicit insertion and text editing passed. Real browser
Tab skipped a wholly clipped field and focused the external After button
(`--red` replay of the fixture exited 1). The candidate's exact source
postimages passed 13 browser journeys on Mac Chrome 159.0.8154.113:

- Canvas 2D at 358px and WebGPU at 700px, both ordinary/system and registered
  Figtree 500 hosts: explicit insertion, direct editing, forward/reverse Tab,
  manual wheel without bounce, disabled hidden control excluded, and external
  start/end traversal without wrapping.
- With a wholly clipped focused editor, the existing parked DOM node has no
  pointer route. New hidden controls have no DOM hit. The revealed 32px field
  is fully inside the scroll viewport before editing.
- The fault control throws during actual Canvas paint; the host invalidates
  the accepted navigation handoff, does not activate the hidden destination,
  and lets actual Tab leave the surface. Modified and composition-marked
  synthetic keydown controls are not intercepted.

Both exact UI trees differ only in three host JavaScript files. The measured
Wasm has the same two font/measurement imports and two semantic owner exports.
The Figtree asset matches its locked SHA256; the actual Canvas measure and paint
fonts are the registered BloodFace and the system face in their respective
binders. Neither profile assumes a private renderer or edits consumer code.

This qualifies ordinary non-modal field insertion and navigation through the
shared reveal planner. Its existing geometry bounds, confirmed-route
constraints and rejection behavior remain in force. Physical IME, screen
readers, different browsers and unqualified native hosts were not tested here;
the native full-reveal evidence is separate.
