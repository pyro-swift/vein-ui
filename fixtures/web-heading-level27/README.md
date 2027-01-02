# Authored heading levels (#477)

Opt in to
`web-font-radio-group-wrapped-runs-passive-leaves-horizontal-reveal-heading-level`
to declare the level of a passive Text heading:

```blood
v.text_box("section", "Section title", .Fill, .Hug, title_style)
assert v.describe_heading_level(2u8)
```

Valid levels are 1 through 6. A bad level or a non-Text target returns
false without altering the declaration. Conflicting duplicate explicit
marks are not admitted as passive headings. The existing
`describe_heading()` remains an unlevelled declaration; the browser's
fallback level is not an authored level.

The level is part of the accepted semantic node and its equality
comparison. The sparse mark signature already incorporates the explicit
mark kind and payload. The same passive ancestry, visibility, name and
action eligibility rules apply. No level follows from the font, position,
name or pixels. The existing native A11yNode layout and encoder remain
unchanged; they do not carry the explicit level.

## Web passive-leaf V1

The existing optional passive-leaf plane alone admits the closed tag range
5–10 at offset 58, representing authored levels 1–6. Tags 1–2 are reserved
for progress and 3–4 for separators in their separate profiles. The tag is
interpreted as a heading level only for a Heading record in this plane.
No record, header, control, value, set position/size or ordinal field is
repurposed. The zero tag still means an ordinary, unlevelled record.
Older readers reject the new tags rather than present an invented level.

The reader validates the role, empty value and zero set fields, and the
host validates the name, bounds, passive relation and focus exclusion.
The level participates in the accepted frame digest. The same passive
span receives the explicit `aria-level`; role changes and unlevelled
updates clear it. It has no focus or input route. The earlier profile
locks, editor reveal patch, and frame ABI 2 remain unchanged.

## Replay

```sh
scripts/web-blood27.sh "$pin27" --heading-level
```

Six headings have the same visible text, size, color and style. The
accepted semantic source, raw passive wire, actual composed ink, DOM
attribute and Chromium AX level are inspected independently. The second
heading changes 2→6→unlevelled→authored 2→Label→hidden→restored. A distinct
unlevelled heading, invalid values 0/7, incompatible target, conflicting
duplicates, ordinary label/image, named control group and real buttons
are controls. The actual button Tab sequence and activation pass, and
teardown removes the passive mirror. Corruptions target the actual
exported record and an unrelated actual group-owner plane. The rejected
frame does not alter the previous accepted level or paint.

With a previously staged unlevelled heading site, replay the old-reader
rejection without rebuilding:

```sh
node fixtures/web-heading-level27/browser.cjs "$levelled_site" "$old_site" --old-only
```

The old unlevelled site may also be replayed with the new abi.js,
window.js and host.js after verifying its original manifest and preserving
all other site bytes. Use the existing
[heading comparator](../web-passive-heading27/README.md). The [field
comparator](../field-horizontal-reveal27/README.md#abi-2-passive-leaf-profile)
similarly checks a retained historical ABI 2 field site under those
three new host files, while preserving its exact original field Wasm
and released editor. This is not a new cumulative field compilation.

## Observed

[Results](results.txt) on Blood 0.0.27, macOS arm64, Chrome
159.0.8154.113. The single explicit-level compile passed 49 pristine
controls, ABI checker and both measured imports. Both compositors
reported authored AX levels 1–6. Unlevelled and authored 2 share the
browser's AX number but differ in the actual authored DOM attribute and
wire tag. All six visible title bands had 226 green pixels regardless
of authored level. Hidden title ink was zero.

Ten malformed-transfer controls (five per backend) and two old-reader
rejections passed. The retained older unlevelled heading witness and
historical field witness passed their released checks on both backends.
The latter's visibility observations remained false/true/false/true.

The accepted source assertions also verify that the conventional native
ABI encoder retains zero level/set fields. This is a Wasm semantic
source check, not a native platform AX/UIA/AT-SPI or Android heading-level
implementation. Physical assistive technology and explicit levels on
native hosts remain unqualified. The fixture does not claim memo-specific
or shaped-text parity.
