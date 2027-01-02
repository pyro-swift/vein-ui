# Ordinary passive Web leaves (#457)

At the predecessor profile, the accepted Blood semantic tree emits a
visible ordinary Label and a named Image but Web exports neither. Web
projects actual button/input hits and specific semantic relations; it
does not publish these unrelated passive leaves. Both renderers still
paint the labels and graphics.

The optional `web-font-radio-group-wrapped-runs-passive-leaves` profile
extends `web-font-radio-group-wrapped-runs`. It uses the existing
accepted semantic walk, including visibility, decoration, role, name and
identity. An independent optional passive-leaf plane uses the reserved
header word 29, the existing 64-byte A11yNode and packed name bytes.
Its count is not constrained by the number of controls. A short transfer
is rejected before paint or semantic reconciliation. Existing readers
ignore the reserved word; using the new feature requires the matching
host and export. The default profiles and their locks are unchanged.

Only named, noninteractive Label and Image leaves under ordinary unnamed
row/column ancestors are admitted in the base layer, without a modal.
An ancestor that owns an action, composite or named structure is not
flattened. Stack-covered sibling text can supply a derived control name;
that distinct case is not flattened either. The existing live-status
transport, value-bearing leaves, and heading roles remain separate.
Decorative and hidden content never acquires a passive leaf record.
The ordinal is derived from accepted semantic preorder relative to the
real controls, not from paint or a guessed geometry order. If control
order is not a unique preorder subset the passive projection is omitted
rather than supplying an ambiguous order.

The browser reconciles stable, visually hidden, noninteractive spans alongside
the actual controls. Plain span text exposes browser StaticText; the
named graphic uses role img and the accepted accessible name. Neither
has a focus stop, an input route, or a second painter. Control ordering
skips these spans; the spans move around the existing control sequence.

## Replay

From the repository root, supply the [historical toolchain](../../docs/blood27.md),
local Chromium, Node and Playwright Core. Set CHROME, PLAYWRIGHT_MODULE,
WASM_CLANG and WASM_LD as needed.

```sh
scripts/web-blood27.sh "$pin27" --passive-leaves
node fixtures/web-passive-leaves27/browser.cjs "$out"
```

For the known negative alone, use `--passive-leaves-parent` on the
build and `--parent-only` on the browser command. The fixture checks
the accepted engine semantic tree from the actual frame before
observing Chromium's AX tree. Both paths load the same registered
Figtree 400 bytes; the render, editor, trap modules and shader are
byte-identical. Both Wasm modules retain exactly the original two font
measurement imports.

## Result

macOS arm64 26.5.2, Blood 0.0.27 candidate profile, Chrome 159.0.8154.113
at DPR 1. [Observations](results.txt) record 20 accepted parent/candidate
states across Canvas 2D and WebGPU, plus two passive-only and two short
transfer tests. Pristine controls passed 49/49; repository invariants
passed 7/7.

The parent AX tree contained only Advance and Confirm. The candidate
exposed the actual ordered sequence: Initial note (StaticText), Sample
chart (image), Advance (button), Trailing note (StaticText), Confirm
(button). Confirm derives its name from a text child; that child does
not become a duplicate passive label. A decorative swatch and visible
decorative caption remain absent from AX. The initial, renamed,
removed, opacity-hidden and restored frames had identical screenshot
color coverage on both parent and candidate. In the hidden state a
transparent paint call can remain; actual pixels and accepted semantics
are the relevant observations. Live keyed nodes survive renaming and
restored leaves reuse their stable scoped IDs. Tab, reverse Tab, click,
Enter and teardown pass; the real two controls remain the same DOM
objects across changes.

An independent nested column contains 40 static labels and one named
painted graphic, with zero controls. All 41 leaf records and ordered
names are present; Tab proceeds directly between external controls. A
test wrapper deliberately shortens the actual copy result on an
otherwise valid changed frame. The host rejects it, retains the prior
accepted state, and never publishes the new leaf names.

The negative site was built and verified first. The additional
passive-only fixture mode was included in the candidate build and
does not alter the ordinary sequence; the original parent site was
retained for its negative replay. The Wasm digests were:

- Parent: `c89ffb543362adb9e3db457ea2e7b9a2b35d789492fd805b2adc79acab61a8cf`
- Candidate: `644ce12909e808a823603687e235148c9dec28ca1dcf6ac22d6e73e94540068d`

A paired full local rebuild may differ in the parent Wasm due to the
added optional fixture mode. The parent and candidate ordinary
observations, and renderer assets, are the comparison criteria.

This is a browser AX witness, not proof of physical screen-reader speech.
The named graphic is a painted `View.rect` (implemented upstream as an
empty column with fixed box and style) marked `describe_image`. Direct
empty-column syntax and uploaded image resource rasterization are not
separately qualified. The scope excludes zero-area nodes, arbitrary
clipped/offscreen/overlay/modal cases, explicit heading levels, complex
semantic hierarchy, editable descriptions, and visual or native AX parity.
