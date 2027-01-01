# Declared one-line end ellipsis

This is an opt-in View capability for [#329](https://github.com/pyro-swift/vein-ui/issues/329). The original [text/group observer](../web-text-group27/README.md) remains the default clipping control.

Use `ui.Style { text_ellipsis: true, ..style }` with an ordinary one-line `View.text_box` or `View.button_box`. The Fill/Hug row in the shared fixture needs no consumer-side width estimate. Explicit multiline declarations and editable fields retain their existing paths. Text trim (cap-height alignment) remains independent.

The engine measures the final padded presented width in natural points and substitutes only the paint run bytes. It measures each candidate prefix together with U+2026, using original extended grapheme boundaries. If the full string fits, it stays unchanged; if even the ellipsis does not fit, the run emits no glyphs. The retained original text, semantics, action target, alignment and surrounding layout are unchanged. The search guarantees a measured fitting prefix, not a globally maximal prefix under nonmonotonic shaping. Exact source, font and width reuse avoids fresh shaping probes on unchanged Paint frames; layout invalidates measurements. The frame's existing UTF-8 splice transports the paint string without a new host ABI or consumer measurement.

This does not introduce an accepted public truncation-state query or a new passive-label AX projection on Web. The native logical labels stay complete, and the existing Web button AX name remains the original full name.

## Reproduce

```sh
scripts/text-ellipsis27.sh "$pin" "$new_native_evidence"
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" \
  scripts/web-modal-authority27.sh "$pin" "$new_web_evidence" ellipsis
```

The Web mode uses only the declared-ellipsis successors and a single measured Wasm shared by the ordinary and registered-font hosts. The existing `all`, modal, hidden, lifecycle and preferred choices continue using their original exact parent profiles.

| Profile successor | UI SHA-256 |
|---|---|
| `mac-field-focus-roles-input-anchor-flow-action-reveal-groups-hidden-action-reveal-preferred-fit-declared-text-ellipsis` | `3e7ee43ef9009841f19d573a545cab774448337293dfd5c1007c6bbee01506e4` |
| `web-common-roles-groups-anchor-flow-action-reveal-hidden-action-reveal-modal-authority-preferred-fit-declared-text-ellipsis` | `883a68f24dd9c31706fca743f5dc8236c6b55451b816c6a5da13056415e5dab1` |
| `web-font-common-roles-groups-anchor-flow-action-reveal-hidden-action-reveal-modal-authority-preferred-fit-declared-text-ellipsis` | `4262b2df08b7ebfcc9e1ed9dba69f3e6e8faceb1bb97c7d8e62dab4f57ebeef7` |

Mac arm64, Blood 0.0.27: scoped actual offscreen Metal submission, accepted run geometry, full logical names and real keyboard activation passed 1/1 after a same-window 358→700→358 point resize. Narrow ordinary Fill text measured 235.641 in 237.652 points; the centered button 78.785 in 84 points; mixed combining/emoji/Hebrew/CJK text 340.242 in 342 points. A 39-byte extended grapheme cluster at 20 points emits only the measured 11.097-point ellipsis. A 4-point allocation emits no glyph. Wide labels and the non-opted legacy clipping control preserve the complete string. No native OS AX bridge or glyph readback is asserted.

Chromium 159, Canvas2D and WebGPU, ordinary and Figtree registered-font hosts: 4/4 actual journeys passed with the same 358→700→358 CSS-pixel resize, complete names in the raw logical name plane and real button AX, keyboard Enter and pointer activation. Actual `fillText` receives the measured fitting prefix and ellipsis; the original default clipping control still receives its full string. The narrow ordinary Fill draw measured 235.067 in 237.824 CSS pixels and the next complete cluster would require 243.017. Registered-font values were 233.717 in 239.937, next 240.429. Both backend paths agree, and wide/restored geometry and text satisfy the assertions. The centered 84-point inner button box receives a fitting label in both faces. The single grapheme and no-token cases also pass.

Shared measured Wasm SHA-256: `9c9dbf19d5260918b8567ba7749f0f9982904c36a8b3c8c70162111c35293211`. Both exact host ABI and render checks passed. No host patch, additional Web text import, or separate renderer was introduced.

## Shared native declaration alignment

The original ellipsis profile family qualifies the ordinary Mac field
renderer and both Web hosts. To use the same public
`Style.text_ellipsis` declaration under the other preferred-fit native
profiles, select their `-declared-text-ellipsis` successors. Each
extends its original exact predecessor with the **same** patch as
above; no renderer, trace, outline or Windows root is replaced. The old
profiles remain available unchanged.

```sh
scripts/text-ellipsis-native-alignment27.sh "$pin" "$d3d11_renderer_repo" "$new_evidence"
```

The gate requires the local public D3D11 renderer repository pinned in
`patches/blood-v0.0.27-win-d3d11.lock.json`. It stages and verifies that
existing root before applying the Windows lineage. No D3D11 runtime
or Vein receipt adapter is asserted by this source check.

Each entry in `native_alignment_profiles.txt` was independently staged
at its original digest and extended with the existing verified
`declared-text-ellipsis` patch. The ten exact successor UI digests are
in the profile manifest.

The portable predecessor refused the public declaration at compile
time (`extra_struct_field: text_ellipsis`, 0/1 executed). Its successor
passed 2/2: the default is false, an explicit true declaration is
available, and the same public View fixture with OutlineText and the
ordinary command encoder produces fitting complete-grapheme ellipses
at 358→700→358 points while retaining original semantic names, legacy
clipping, and keyboard action routing. All 49 stock controls passed.

The other nine native successor checks are exact source staging, not
separate runtime qualifications. Their Mac/Windows renderer behavior,
instrumented trace execution, and physical display/accessibility are
not asserted here. The original offscreen Mac and Web ellipsis
qualification above is unaffected.
