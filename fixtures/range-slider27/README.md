# Web range sliders

The opt-in Web profiles project an explicitly marked, ordinarily actionable canvas
control as a slider. The same declaration works for each independently keyed thumb:

```blood
v.canvas_static_styled("thumb",ui.Size{w:240.0,h:32.0},style,paint)
v.on_click(.Keep)
v.describe_label("Lower")
v.describe_range(current,lower,upper,true,true)
v.on_key(.Right,ui.Mods{},.Increase)
v.on_key(.PageUp,ui.Mods{shift:true},.IncreasePage)
```

The existing hit, focus order and drag route remain the physical authority.
The declared current, minimum and maximum are the original signed f32 values;
the application owns updates, quantization, step size and any constraints
between thumbs. An absent, conflicting or invalid slider declaration leaves
the previous control role intact. An ordinary text field, select-only editor,
non-slider range or selectable button does not become a slider.

Unmodified Up/Down/Home/End already use the accepted button-key mask. The
successor adds Left/Right, unmodified PageUp/PageDown, and explicitly bound
Shift+PageUp/PageDown for the actual focused slider. An unowned chord does
not acquire an app command. Other modifiers, composing events and repeats
do not dispatch these new routes. Page scrolling and Tab retain their normal
fallbacks. Existing button, field and number-editor paths remain unchanged.

The existing strict extended owner plane uses kind 13 with the three spare
words preserving the raw f32 range bits, and six high bits carrying only the
extra exact accepted chords. The decoder admits those bits solely on kind 13;
a previous host rejects the new record rather than misinterpreting it.
The projection never creates a separate hit or focus proxy. The two previous
profiles and all native profiles retain their exact identities.

## Replay

```sh
scripts/web-anchor-flow27.sh --range-slider "$pin27" "$new_baseline_evidence"
scripts/web-anchor-flow27.sh --range-slider-candidate "$pin27" "$new_candidate_evidence"
```

The evidence directory must not exist. Both host variants share one compiled
Wasm. Private compilation stages are reclaimed on exit; the optional evidence
directory retains the actual sites, hashes and browser logs.

The baseline ran the exact `web-mixed-ordinary-groups` ordinary/font profiles
on Canvas 2D and WebGPU. Both thumbs were exposed as buttons with no range
attributes; Left/Right, PageUp and the two shifted Page chords dispatched no
action. Up, Down, Home, End, pointer drag and Tab already worked. Baseline
shared Wasm SHA-256: `828e94d039409e512d33e73b32cd4cbfed3582e5eb8b42082db4d24c1716cf07`.

The new direct successor profiles are:

| Profile | UI SHA-256 |
|---|---|
| `web-range-sliders` | `d04092cd452ff114102ba4b9b94bac20aae90512f9db352323e867da5d06c90f` |
| `web-font-range-sliders` | `9b9b5cbe1c3cb0654dc04a79c8f995024cd0b40ed4c8daf3e06e83f0d061f169` |

Candidate shared Wasm SHA-256:
`18b7309892443a5d34eaa04008cf6012d734ed9be205af2b2ecf9fa55a014cb8`.

Four actual browser journeys verify declared roles and signed fractional bounds,
exactly one command for each of the nine lower-thumb test chords, upper-thumb
Right and PageDown without changing its sibling, and single-thumb End (20)
followed by Left (19.5). The same tests exercise pointer drag, Tab, disabled
controls, composition/modifier/repeat controls, unowned PageDown, removal of
the mark, replacement, an invalid range, ordinary text and non-slider ranges.
Sixty-four malformed relation probes were rejected. Four cross-reader
contexts confirmed the preceding host rejects the new frame.

This qualifies Web canvas-backed slider controls, not a new native accessibility
role, physical assistive technology, native platform input, or arbitrary
composite/modal slider presentations.

To replay the opposite reader direction without recompiling, pass the old
artifact directory and the new host directory (both host.js and window.js):

```sh
node fixtures/range-slider27/browser.cjs "$old_evidence/ordinary" --host-override "$new_candidate_evidence/ordinary"
node fixtures/range-slider27/browser.cjs "$old_evidence/font" --font --host-override "$new_candidate_evidence/font"
```

All four historical-Wasm/new-host journeys retain the previous button role and
legacy key behavior. A separate retained mixed Group/List/Number fixture using
the same new host and decoder passed four browser contexts with its numeric
editor, actual list ownership and prior malformed-relation refusals intact.
The final slider replay also checks raw Chromium AX current value and bounds,
same-ID range removal, old detached proxy rejection and the disabled role.
