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
`web-font-radio-group-wrapped-runs-passive-leaves-heading` profile. It
admits existing Heading leaves using the same eligibility and
ancestry predicates, accepts their existing wire discriminant and
sets `role="heading"` on the same passive span. Neither the frame
format nor another profile changes.

```sh
scripts/web-blood27.sh "$pin27" --passive-heading-positive
```

[Matched results](results.txt) show the named heading in the wire and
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
