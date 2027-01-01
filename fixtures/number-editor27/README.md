# Web numeric text editor

This is an opt-in Web projection of the existing Blood 0.0.27 declaration:

```blood
v.field("quantity","Quantity",draft,ui.FieldSpec{h:.Fixed(32.0)}){move t=>.Edit(move t)}
v.describe_range(current,min,max,true,false)
v.on_key(.Up,ui.Mods{},.Increase)
v.on_key(.Down,ui.Mods{},.Decrease)
```

The single-line input remains an HTML text editor. The existing explicit
adjustable, non-slider range on a real projected text field supplies a
spinbutton role and its declared current value and bounds. Range data
preserves the original signed floating-point bits. It is not derived from
draft text or a JavaScript step calculation. The application owns its
numeric validation, bounds handling, draft and commands. A consumer without
a valid numeric value must omit the declaration or supply an invalid range;
the Web projection then remains an ordinary text editor. The engine does not
infer a number from an arbitrary label, value, input field, slider, progress
indicator or autocomplete.

Only the confirmed focused field's existing exact key bindings authorize
unmodified Up/Down. A direction without a binding, a disabled/read-only
field, unaccepted frame, ordinary text field, modified/repeated keydown or
composition does not acquire that route. Text insertion, selection,
composition, Enter, Escape and Tab continue on their existing paths.

The two additive Web profiles use kind 11 in the existing strict extended
owner plane. Three spare words of the owner record preserve current, min
and max as their IEEE-754 f32 bit patterns, while actual control identity,
geometry, label and draft value remain unchanged. The original focused
control's owned-key mask carries the two directions. The host validates
the numeric relation, strips only its records, and retains prior group,
dialog, live-status, select-only and field metadata.

## Replay

On Apple silicon with the checked Blood 0.0.27 pin, local linker,
Chrome and Playwright:

```sh
scripts/web-anchor-flow27.sh --number-editor "$pin27" "$new_baseline_evidence"
scripts/web-anchor-flow27.sh --number-editor-candidate "$pin27" "$new_candidate_evidence"
```

Both ordinary and registered-font binders share one compiled Wasm per
invocation. Build stages are private and reclaimed on exit. The evidence
directory must not exist; it retains the actual browser logs, pin and site
hashes. The candidate also retains its exact previous host source and runs
the explicit refusal tests.

The baseline on the historical `-live-status` profiles observed no Up/Down
dispatch and no spinbutton range projection in any of four actual Chrome
Canvas 2D/WebGPU, ordinary/font journeys. The typed field contained 12.5,
with a declared range of -2.5 to 15. Ordinary text, modifiers, actual IME
composition and commit, replacement, disablement, invalid declaration and
Tab controls remained working. The initial baseline Wasm SHA-256 was
`cb1538f394f7d4784ffaafc4d4f137aae3e57a98111fc03e9504ec0d2794a1d2`.
Subsequent candidate fixture controls add the unmarked/missing field,
mixed group/live owner, and slider/progress/autocomplete distinctions.
No native host-level spinbutton or physical assistive-input claim is made.

## Qualified Web result

The direct successors of the ordinary and font `-live-status` profiles
end in `-number-editor`.

| Profile | UI SHA-256 |
|---|---|
| Ordinary host | `92752919e4f0cec7edc55dfcf90a9f82ed4dbe6227f541ad6e03c2ef87ef4186` |
| Registered-font host | `c8032e6755ad65db60c55e0b8107d26ed2c6e6e5b21e0702f958d1a9484621b9` |

The final shared Wasm SHA-256 is
`660779ffc12ed425f24e8fb2614d7c0f8a53f0c9b76a5393aeaf6db63d151952`.
All four actual browser journeys passed. Chrome reported the spinbutton
role and the explicit bounds; real Up/Down moved 12.5 → 13 → 12.5.
Signed stepping and boundary clamping operated in the fixture's commands.
The actual editable input also retained its ordinary text and IME path.
The same control lost the numeric attributes when its declaration was
removed, and a newly keyed control received its own current attributes.
An unmarked field preceding the numeric field was removed and reinstated
during replacement; neither it nor the following ordinary field acquired
numeric semantics.

The accepted focused-field route permitted only bound directions. Actual
modifier, repeat, missing direction, disabled field, invalid range, slider,
progress, autocomplete, composition and Tab controls passed. Sixty
malformed or contradictory wire records were refused across the two
backends and two binders. The same actual frame retained the named Group
and ordinary polite-status records. The immediately preceding hosts
refused the new records in all four contexts; the new hosts read the
retained previous Wasm in four control journeys without claiming numeric
semantics or changing the historical input behavior.

To replay that latter compatibility direction against the retained
baseline artifact:

```sh
node fixtures/number-editor27/browser.cjs "$old_evidence/ordinary" --host-override "$new_candidate_evidence/ordinary/host.js"
node fixtures/number-editor27/browser.cjs "$old_evidence/font" --font --host-override "$new_candidate_evidence/font/host.js"
```

The range collector reuses the existing ordered projected field-node map
and validates the current declaration ID before a binary mark lookup. It
does not scan the entire declaration tree for each ordinary field. No
renderer, native route, text model or native profile is changed.
