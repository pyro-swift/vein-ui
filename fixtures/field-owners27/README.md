# Feedback on the existing editor

A field has a name, a value, two independent states and up to two
descriptions. The application decides which feedback to show. The engine
does not validate text or infer severity from a message.

```blood
let owner = v.scope_id()
v.field("entry","Address",s.value,ui.FieldSpec{}){move t=>.Change(move t)}
v.describe_composite(ui.CompositeSem{
    role:.TextEntry, required:true, invalid:s.invalid,
    description:owner.child("hint"),
    error:if s.invalid {owner.child("problem")} else {ui.Id.none()},
    status:if !s.invalid {owner.child("advice")} else {ui.Id.none()}
})
v.text("hint","Street and number",ui.StyleId.none())
if s.invalid {v.text("problem","Missing number",ui.StyleId.none())}
else {v.text("advice","Region found",ui.StyleId.none())}
```

Keep popup `expanded` and `controls` in this same declaration. The
description is the hint; the second reference is the error when invalid,
or an advisory status otherwise. A missing target leaves no stale text.
A missing error does not turn an invalid field valid. The defaults are
false for both flags and no status. The direct Scene keeps the existing
label and value and prunes missing targets in its current semantic tree.

## Web projection

Only a projected single-line TextField with TextEntry metadata can carry
the extension. Each reference must resolve to a nonempty Label in this
frame. The host maps independent states to `aria-required` and
`aria-invalid`, removing false attributes. It does not enable browser form
validation. The original input describes its canvas-rendered labels via
`aria-describedby` references to hidden text in the same host. These are
not actions, controls or extra tab stops. A warning or success can change
the second description without indicating an error.

When declaring field metadata, include the [preview forwarder](export.blood).
Header word 27 counts optional 64-byte records, at most one per control.
The existing choice plane rejects unknown kinds, so its count, reader and
format stay unchanged. Each field record reuses the accepted control's ID,
parent, role, flags and geometry. Its two UTF-8 slices index the current
names plane (hint, feedback). The reserved word carries required and invalid
in bits 0 and 1; pad is zero. These are separate records, not changes to
the real controls' choice and navigation bits. A zero count requires no
export. A nonzero count requires a complete validated copy before paint.

## Replay

```sh
scripts/web-blood27.sh "$pin" --field-owners
# Set OUT to the printed Field owner previews directory.
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" node fixtures/field-owners27/browser.cjs "$OUT"
```

The two opt-in profiles extend the existing select-only profiles:

- `mac-orphan-portal-focus-multiple-lists-inline-anchor-hug-select-only-fields`
- `web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus-tab-exit-select-only-fields`

Observed on macOS arm64, Blood 0.0.27 and Chrome 159.0.8154.113:

- The parent explicitly declared hint and error IDs. Neither description
  reached the browser. The old host with new Wasm and new host with old
  Wasm also remained usable without the extension (six runs at 358 CSS
  pixels across Canvas 2D and WebGPU).
- On both backends at 358 and 700 CSS pixels the browser DOM and Chromium
  accessibility tree reported two independent editors named Address. Editing
  one cleared only its error, exposed advisory feedback, then removed the
  descriptions and required state. The test checks the original input
  objects, current focus, Tab in both directions, an editable list popup
  and the error returning on clear. Both modules were import-free.
- The Web Surface native-compiled suite passed 27/27. The Mac-profile
  direct Scene uses FakeShell and OutlineText. It checks focused editor
  ownership, missing targets, and state-only changes with a fixed value.

This is not native AX, UIA, AT-SPI, physical screen-reader, or retained
wrapper qualification. To roll back, omit the new fields and forwarder
and use the preceding select-only profiles.
