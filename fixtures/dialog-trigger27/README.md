# Declared dialog names and typed popup triggers

This diagnostic separates accessible names, trigger relationships and hit routes
from the accepted modal policy. It uses two independently keyed anchored
dialogs, two ordinary trigger buttons and an unrelated expanded button.
There are three modes: non-modal passive dialog, modal passive dialog, and
non-modal dialog with an independent panel action.

On Apple silicon, with the checked Blood 0.0.27 pin and installed Web linker,
Chrome and Playwright:

```sh
scripts/dialog-trigger27.sh "$pin27" "$new_evidence"
```

The runner verifies the pin, uses a private disposable build stage, and
reclaims it on exit. The evidence directory must not exist. It retains the
native output, both browser transcripts and independently hashed browser sites.
Use the retained sites for a strict capability replay without compiling again:

```sh
node fixtures/dialog-trigger27/browser.cjs "$new_evidence/site" --require-name --require-trigger
node fixtures/dialog-trigger27/browser.cjs "$new_evidence/font-site" --font --require-name --require-trigger
```

The historical profile IDs used by this runner remain fixed. On Blood
0.0.27 source 635fdfc3b31d20361847ba01d5da6d3fd8193937:

| Scope | UI SHA-256 |
|---|---|
| Native accepted modal authority | `67fe9865e303d6a7b133d88d927a14a4840803081216e843a094d9417e9ad23d` |
| Web ordinary combined authority and preferred fit | `42345067903784363b3854380537a7edca47ca487980383ad9fd7a073a6a08ed` |
| Web registered-font combined authority and preferred fit | `bcc08e5106ef3139361384cb01000c9e8905d44c8371f24ae6299c8169dd29c7` |

The native direct Scene checks passed 2/2, including accepted replacement,
stale routes, stable-key reuse with a new generation, and rejection of both
retired and unpresented actions across a dropped replacement. The native
semantic tree retains the authored names.

Chrome 159 passed the real open, independent panel click, replacement,
close, reopen and focus controls in all twelve ordinary/font, Canvas 2D /
WebGPU, and mode combinations. The compiled Wasm was shared across the two
host binders (SHA-256
`2ee1aa01e32457e720bfc0b2d4ed80c8acf45598cf2510c99dde34a8722be090`).
Neither declared dialog name nor a typed popup trigger requirement passed
(0/12 each):

- The passive non-modal dialog has no projected Dialog role.
- The modal wrapper is named "Dialog" instead of its declared name.
- The independently actionable panel is projected as a button bearing its
  declared name, not as a dialog.
- Real controls open and close the panels, but the ordinary expanded marker
  alone cannot distinguish a closed popup trigger from an unrelated button.

The default runner is observational for these two unsupported capabilities,
not a green qualification for dialog names or typed triggers. The explicit
strict switches fail on those missing capabilities. Physical assistive
technology, other hosts and modal pointer behavior are outside this witness.
