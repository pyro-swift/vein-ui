# Masked field direction grants

An adjustable, editable single-line field can expose the exact plain vertical
direction keys already handled by its masked input callback:

```blood
v.field("quantity","Quantity",draft,ui.FieldSpec{}){move t=>.Edit(move t)}
v.describe_range(current,min,max,true,false)
v.on_input_masked(ui.InputMask.of(.Key).with(.Composing)){move e=>reply(move e)}
v.describe_masked_field_directions(true,true)
```

The last declaration is an admission hint, not a message or a handler. The
field must have a real admitted Scene-owned masked Key handler and an actual
valid adjustable non-slider range. The flags select unmodified Up and Down
independently. The callback remains the sole owner of the app command and
can return Send, Take or Pass, including its own same-turn composition
barrier. Do not attach static Up/Down bindings as well: the Web grant refuses
both directions when those sources conflict, or when the declaration is
duplicated or the Key handler is absent. A zero mask, an unowned direction,
a read-only/disabled field or an invalid numeric declaration does not grant
an app command. Ordinary text and existing field editing routes are unchanged.

The shared Scene patch keeps a plain Up/Down from dispatching a static command
or moving the caret while the current admitted field holds live preedit.
It first allows the existing masked input probe, if any, to take the event.
The application still owns numeric validation, the draft, step sizes and
the decision whether to update its declared range. This fixture deliberately
commits a non-numeric draft to distinguish correct input routing from
application numeric validation; it makes no claim about that validation.

## Historical boundary

On the historical #444 profile, the masked-only field received ordinary
direct Scene directions yet did not receive them from the actual Web
numeric control. A redundant static binding did receive Web directions,
but bypassed the masked callback in direct Scene routing even during live
preedit. With a draft of 3 and two previous commands, an Up during active
preedit sent a third static command, changed the draft to 4, and cleared
preedit. A fresh independent sequence with explicit unmark followed immediately
by Down sent another static command (draft 2), despite the caller's still
active same-turn barrier. Focus and the field route remained valid in both.
The static-only live-preedit case also sent an unwanted command.

The shared successor prevents the live-preedit case for ordinary static
directions as well. A legacy combination of static directions and a masked
handler, without the new grant, still retains its historical precedence
after an explicit unmark. That combination is not the migration path:
remove the redundant static bindings and grant only the directions the
masked callback actually handles. This preserves normal static bindings
outside live composition rather than silently changing their precedence.

## Replay

```sh
scripts/web-anchor-flow27.sh --field-keys "$pin27" "$new_baseline_evidence"
scripts/web-anchor-flow27.sh --field-keys-candidate "$pin27" "$new_candidate_evidence"
```

The baseline records expected historical behaviors. It runs direct Scene
logical input through the actual public declaration and the ordinary and
registered-font browser binders. The candidate checks the portable successor
with actual direct Scene input (FakeShell/OutlineText, not physical keyboard
or OS IME) and one shared compiled Wasm for the two host variants. The optional
evidence directory must not exist; it retains exact site and binder hashes
and actual logs. Private compilation stages are reclaimed at exit.

Original baseline shared Wasm SHA-256:
`107a6e6f8b6de58a50d9bde977a4fe54298f60a3b3da57f74e489421c6ab0b47`.
The baseline source was frozen before adding the candidate declaration seam;
later test-only improvements preserve the reproduced initial cases.

## Qualified successors

One common source patch is applied after each of the 11 existing
`*-polite-notice-declaration` leaves. Their individual successor identities
are listed in the locked profile manifest. The actual portable direct
Scene result uses `portable-field-direction-grant`
(`43659a2449e11979a2bbc9dd37e7efff052eff468eafcb219fcfc8f749650671`).
The other native leaves have source-only exact compatibility checks, not
additional native OS or physical IME qualification.

The two Web leaves apply the same common patch followed by the surface-only
grant patch:

| Profile | UI SHA-256 |
|---|---|
| `web-masked-field-directions` | `037e87c81f61337e7c8d7e6dad7a1abdbc3fa28bc18b4de6340be3f6194b05c8` |
| `web-font-masked-field-directions` | `63e34d315bab4cc0485da5aeda676ab81ee50fff163b8ba3dfb81a7c8371ad56` |

Candidate shared Wasm SHA-256:
`170a33de489532446a7766bc692eda7239411a645efcc9b493b1a65c6519cb4c`.

The grant reuses the existing numeric owner record and accepted direction
mask bits. No host/decoder, renderer or new ABI is necessary. All ordinary
and registered-font host JS modules and shader bytes are unchanged from
the preceding profiles. Existing profile identities are unchanged.

The five direct Scene tests confirm live static preedit protection, masked
behavior before/during/after composition, the explicit legacy unmark
counterexample, and grant-driven live plus same-turn unmark behavior.
The latter preserves the draft, action count, preedit state, focus and field
route until the application finishes its input turn; the next accepted
frame resumes the existing masked direction command.

Four actual browser journeys (Canvas 2D/WebGPU with ordinary/registered-font
host) verify the same spinbutton range projection and exactly one masked
command for each of Up/Down with the explicit grant. Actual browser composition
protects the draft; commit and subsequent permitted direction recover. The
raw accepted control masks across ten independent modes were
`[0,3,3,3,0,0,1,0,0,0]` in all four contexts: unmarked masked-only,
legacy static+masked, static-only, explicit grant, disabled, read-only,
Up-only, conflict, duplicate and missing handler. Ordinary text, replacement
and retired focus remain covered, along with modified directions, repeat and
composition-event controls on the new grant itself. No native OS IME, physical input or
application-specific numeric validation claim is made.
