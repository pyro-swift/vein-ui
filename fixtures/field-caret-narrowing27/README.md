# Focused caret visibility on narrowing (#482)

An ordinary retained single-line field can have a visible collapsed
caret before a layout-only shrink, then retain its old horizontal
scroll offset after the accepted rectangle becomes narrower. Value and
selection are unchanged; the accepted-edit reveal from #471 does not
run because there was no overwrite.

This opt-in cumulative Web profile leaves the existing accepted-edit
contract intact. Before a genuine decrease of the accepted rectangle's
width, the host asks the same active ordinary editor for a one-frame
visibility witness, and only when the element stays in the same host.
The actual width, scroll extent, current value and
collapsed selection must agree with that accepted owner before the
style change. Only a previously visible caret with the same value,
selection and focus is eligible for a minimal correction after the
content client width actually decreases. Native input bounds supply
endpoint positions and the previously qualified ASCII prefix geometry
supplies a bounded middle position. A hidden caret from intentional
user scroll, range selection, composition, parked/retired/disabled or
readonly input, other editor type, unchanged layout or another owner
does not create an obligation. No outer container scroll, input event,
selection change, new renderer or wire binding is introduced.

The profile is the direct child of
`web-font-radio-group-wrapped-runs-passive-leaves-horizontal-reveal-heading-level-reading-list`.
Other profile pins and previously qualified editor behavior do not
change. Scope remains ordinary left-aligned horizontal ASCII input.
Insets-only or unsupported shaping/alignments, physical IME behavior,
native backends and independent platform screen readers are outside
this qualification.

## Replay

Reuse the exact historical #473 ABI 2 `current-fixed` field site and
its full checksum manifest. Provide an exact staged cumulative parent
workspace, as in #483, and a private empty output directory:

```sh
fixtures/field-caret-narrowing27/stage.sh "$parent_source" "$field_site" "$field_manifest" "$out"
node fixtures/field-caret-narrowing27/browser.cjs "$out" --old-only
node fixtures/field-caret-narrowing27/browser.cjs "$out"
```

The stage helper verifies the full profile postimage, the exact
historical field Wasm and complete site manifest, then changes only
the admitted host files. The matched parent and candidate differ only
in editor.js and host.js and share the same Wasm. The old-only replay
is also the discriminating negative.

The browser changes the actual surface width; it never directly sizes
the engine-owned input. It checks visible prior caret, unchanged
accepted model, DOM identity/value/selection and outer scroll, actual
horizontal aperture and an independent same-style ordinary HTML input.
If a raw browser shrink itself leaves the caret hidden, native
navigation restores the same caret. For the middle-edge case where
native navigation itself scrolls too far, an independent same-style
input is sampled at the minimum aperture measured from its own
caret advance and width; the raw and navigated states are both logged.
End, middle edge, visible middle, prefix, independent second owner,
intentional scroll, range selection, composition, accepted edit,
short text, blur, previously fitting text and readonly are distinct controls. The same journey is
required in both Canvas 2D and WebGPU.

## Observed

Blood 0.0.27, macOS arm64, Chromium 159. Both actual Web backends
produced the same result from the exact retained field Wasm
`36a1db418dc0e80a94df344accb9cf730e5f2c5bae811421eb54c1ee58f761b3`.
The narrowed content width was 222 px (previously 280 px).

| Case | Parent scrollLeft | Candidate | Matched reference | Aligned ink difference, parent → candidate |
| --- | ---: | ---: | ---: | ---: |
| End, 144 characters | 621 | 679 | 679 | 756 → 0 |
| Middle, caret 141 | 621 | 658 | 658 | 746 → 0 |
| Visible middle and prefix | 0 | 0 | 0 | 0 → 0 |
| Independent second owner | 598 | 656 | 656 | 770 → 0 |
| Previously fitting, 42 characters | 0 | 38 | 38 | 819 → 0 |

The raw ordinary input also retained stale scroll on narrowing.
Native Home/End navigation revealed the tail; native middle
navigation instead scrolled all the way to 679, whereas the candidate
needed only 658. The reference at 658 was measured independently in
the ordinary browser input. Selection and value were unchanged, and
no accepted edit was sent by the resize.

Intentional hidden-caret scroll and range scroll stayed at 17 px.
A previously visible range stayed at 621 even though its end became
hidden. A readonly field stayed at 28 when its maximum increased to
78, and the real IME preedit stayed at 647 while the maximum increased
to 705; cancel restored the value. Neither is the active ordinary
collapsed-caret contract. The accepted-edit reveal, identity, short
value, blur, other owner and outer layout/scroll checks passed.

The cumulative staged UI SHA-256 is
`1c4a72c909459f423cda97fb1fc13695790e6c1cdf8599625acdc0cacfa0d8a9`.

Compatibility replays used the unchanged existing browser drivers. The
original #473 field binary and its original unfixed site retained the
four-lane `[false,true,false,true]` accepted-edit contrast with the new
candidate host/editor as the fixed site. The exact previously built
#478 heading-level and #483 reading-list sites retained their complete
valid sequences and ten and fourteen malformed-transfer rejections,
respectively, when staged with the new host assets. These are host
compatibility replays of verified binaries, not fresh native or Wasm
build qualification.
