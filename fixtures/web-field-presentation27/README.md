# Web single-line field presentation (#461)

The opt-in `web-font-radio-group-wrapped-runs-passive-leaves-field-presentation`
profile pairs Web ABI 3 with its matching host scripts. ABI 2 remains
unchanged; selecting the preceding profile rolls back. Both readers reject
a mixed pair before interpreting the presentation plane.

The accepted control projection already supplies field identity and bounds.
The additional 48-byte record supplies the projected member generation,
frame serial, resolved font face and logical size, text alignment and
content insets relative to the control. It reuses the same medium-aware
text rectangle as the field chrome and paint encoder. No new per-editor
scene scan, native ABI, second value model or painted duplicate text.

The Wasm frame wrapper exports `read_surface_field_presentations`, like
the existing optional planes. The binder checks the complete field
relation, current serial, generation, record count, font registration and
geometry before returning the frame. It uses the same font registry as
label measurement and painting. State advances only on a successfully
decoded frame. A retained field updates through its existing input; a
new generation at an old ID disposes the old editor. No component-specific
CSS is needed. Legacy profiles are not affected.

## Replay

Use the pinned Blood 0.0.27 compiler/source and local Chromium as in
[the measured Web gate](../web-wrapped-runs27/README.md). Set
`out` to the printed evidence directory.

```sh
scripts/web-blood27.sh "$pin27" --field-presentation
node fixtures/web-field-presentation27/validator.cjs "$out"
node fixtures/web-field-presentation27/browser.cjs "$out"
python3 -B fixtures/web-field-presentation27/labels.py "$out"
```

The last check uses Pillow to compare adjacent-label screenshot ink.
The declarations and font artifacts are identical across both builds.
The browser test uses actual Canvas 2D and WebGPU, and verifies computed
input style, retained identifiers and nodes, accepted declaration and ink
before suppression, actual screenshot ink, and no published duplicate
field runs. The parent remains a negative visual control but must edit
and restore text successfully.

## Observed result

macOS arm64, Chrome 159.0.8154.113, Blood 0.0.27. The parent was
tested at DPR 1; candidate DPR 1 and DPR 2. Six journeys with nine phases
each, 102 field observations in total. The input size and backing-store
density change independently: 13 to 22 logical points at both DPRs.
The measured `Figtree` face differs from the close-advance
`Instrument Sans` control (66.2256 and 67.3269 pt for the same string at
13 pt); the two produce different raster patterns.

| Check | Parent | Candidate |
| --- | --- | --- |
| Declared Figtree 22 pt | 13 px system-ui | 22 px registered Figtree |
| Asymmetric plain text rect | 18,40,240,40 | 40,43,192,30 |
| Asymmetric padded-parent text rect | 38,148,240,40 | 60,151,192,30 |
| Glyph ink x range in asymmetric field | 11–79 | 33–142 |
| Zero inset glyph left edge | 11 | 1 |

The adjacent label's ink is byte-identical to the parent at DPR 1; at
DPR 2 logical ink bounds differ by at most two pixels. The padded
parent's translation is applied once. Both field identities
and outer 260 × 40 bounds remain stable from stock to registered font,
larger declared size, pitch-only change, asymmetric inset, stock restore
and zero inset. A hidden field is absent; after reappearing, its identity
is the same but its generation and editor are new. A selected range
survives the font size change on the same focused input. Twelve ordinary
edit/restore round trips, six CDP composition cancel/commit and six
long-value caret/scroll restores passed. On the candidate the long value
at 22 pt scrolled 680 px with a 192 px content width and a collapsed caret
at 46; the parent also edited and restored it.

The decoder passed two positives and 14 invalid relation controls without
partial application. Actual binder tests rejected both mixed ABI pairs,
a stale header before reading records, stale record serial, short transfer
and retired edit; the following valid frame recovered. New surface
instances started fresh. Additional test-only generation faults showed
the existing composing input survives another field's generation change,
while the retiring composing editor cannot commit into its replacement.

Pristine prerequisites 49/49; repository invariants 7/7. Native wire layout and the earlier profile
definitions are unchanged. The final JS-only correction was staged from
pristine source, compared against every non-JS package file from the
verified compiler build, and used the unchanged Wasm. The ABI layout
check passes.

## Qualification boundary

This is a bounded, ordinary single-line registered-text host profile.
Declared single-line line pitch is preserved by the engine but does not
set arbitrary CSS line-height: the HTML editor retains its natural line
box. Independent logical point size and backing density were exercised,
not scene animation/transform, global OS text scale or native baseline
parity. Nonuniform presentation scale, unsupported font features and
invalid geometry fail closed. Partial clips, other transform cases,
read-only and empty-field cases, additional scripts, OS IME/AT and
physical display have not been qualified here. CDP composition is not
physical IME proof. Pointer priority is separate (#334). ABI 2's
historical mock runner is an ABI 2 contract; these actual browser and
wire fixtures qualify the opt-in ABI 3 path, not all prior mock scenarios.
No default or application deployment is changed.
