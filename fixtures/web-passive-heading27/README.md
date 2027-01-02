# Passive heading differential (#475)

The ordinary opt-in `web-font-radio-group-wrapped-runs-passive-leaves`
profile admits Label and Image records. Blood 0.0.27 supplies
`View.describe_heading()` for a Text leaf, yielding semantic Heading
(role 5) without a numeric level or action. The existing profile's
admission predicate does not select Heading. This witness checks the
whole path rather than assuming where the name is lost.

```sh
scripts/web-blood27.sh "$pin27" --passive-heading
```

The fixture independently asserts the accepted Blood semantic node and
name, reads the real passive-owner plane, walks Chromium's AX tree in
reading order and inspects paint calls and composed green heading ink.
Both Canvas 2D and WebGPU must preserve an adjacent ordinary label and
named image. The same key changes from named Heading to a renamed
Heading, then to an ordinary Label, disappears at zero opacity, and
returns to Heading. The title's text style is identical across roles.
The live button identities and Tab/action route remain unchanged when
replayed and resized. An incomplete passive plane is refused before new names or paint
reach the mirror; the prior accepted snapshot remains coherent.

The expected negative is a visible Heading with correct Blood source
role and name but no corresponding passive-plane or browser AX entry;
the same-key Label phase is a positive control. `browser.cjs <site>
--present` specifies the future positive expectation without inventing
a level. It requires semantic Heading, its name, passive DOM (no
numeric level attribute, focus, or input route), and reports the
browser's own AX level property separately. A browser-provided default
does not constitute a supplied engine level. This does not qualify
physical screen readers, nested heading containers or overlays.

The additive correction is the opt-in
`web-font-radio-group-wrapped-runs-passive-leaves-horizontal-reveal-heading`
profile, retaining the exact editor-only horizontal reveal fix. It
admits existing Heading leaves using the same eligibility and
ancestry predicates, accepts their existing wire discriminant and
sets `role="heading"` on the same passive span. Neither the frame
format nor another profile changes.

```sh
scripts/web-blood27.sh "$pin27" --passive-heading-positive
```

The initial [direct diagnostic results](results.txt) applied the same
heading patch to the original passive-leaves profile before composing
it with the editor-only successor. They show the named heading in the wire and
Chromium AX tree on both backends; Chromium reports default level 2,
although the actual element has no `aria-level`. The engine still has
no level declaration. This is a name/role correction, not qualification
of a document outline. The same-key Label has no heading role or AX
level, and the accepted hidden phase has no title. The measured
heading and image ink counts agree with the parent in all 14 matched
snapshots. Both backends refuse the incomplete transfer without
advancing accepted state or publishing new names or paint. The
previous accepted snapshot remains visible, including its previously
accepted heading in the new profile.

### Cumulative verification

The direct heading diagnostic and the published cumulative profile
differ in exactly `editor.js` throughout the staged UI tree. The
cumulative lock was staged through the already released ABI 2
horizontal-reveal parent and verified at
`75ccac2d7e9a47ef8ae6531cbe758f7a019b1de005cd6437c7e8b334b0691027`.
The direct diagnostic Wasm
(`6aa50e85f4215c608c7a31161035a0667556b16689376fc280a662a017ae8ce8`)
and all other served files were reused byte for byte. Both browser
lanes passed with all 14 observed heading snapshots identical;
the positive entry above provides a fresh cumulative build when
replay artifacts are unavailable.

A second control reused the exact historical [ABI 2 field
fixture](../field-horizontal-reveal27/README.md#abi-2-passive-leaf-profile)
Wasm
(`36a1db418dc0e80a94df344accb9cf730e5f2c5bae811421eb54c1ee58f761b3`).
Its released reveal site differed only in the new cumulative host.js;
the released editor and comparator were unchanged. Both predecessors
still failed the expected visibility checks and both cumulative host
lanes passed the existing caret, ink, composition, resize, readonly and
owner-lifecycle controls. This establishes compatibility with the
retained historical field binary, not a newly compiled cumulative
field fixture.
