# Explicit Radio group

This independent fixture declares four ordinary Button actions in a
named horizontal Row, each with `CompositeSem{role:.Radio,checked:.On|.Off}`
and a caller-controlled selected value. The third member is disabled.
The two modes differ only by whether the existing explicit
`describe_roving_tab` declaration is supplied.

```sh
scripts/web-anchor-flow27.sh --radio-group "$pin27" "$new_evidence"
```

The original predecessor witness reused `web-roving-tab` and
`web-font-roving-tab`, on one compiled Wasm (SHA-256
`8b8c5ee508fbf7865e4d163bb8ec0224f3ecf4b7e17686ca5efab3d27ec7c8ca`).
Direct Scene 1/1 executed both modes. The actual Radio composite On/Off
state was retained; the base logical role was Button. The distinct
legacy `describe_radio` declaration used Role.RadioButton. Native direct
Right/Left/Home/End moved focus to 4/2/1/4 after one activation of Choice 2.
Movement did not select or activate. Tab remained sequential in both modes.

All eight actual Chrome contexts (two declaration modes ×
ordinary/registered-font binder × Canvas 2D/WebGPU) observed Button
roles with no checked attribute. The named group owned only the current
selected Button: Choice 1 initially, Choice 2 after pointer activation.
That member had `aria-pressed=true`. The real focused Button wire
advertised mask 12 (Home and End), but not Left or Right.
Both horizontal routes were unconsumed; Home and End moved focus.
Tab visited 1, 2, 4 and After; reverse from After visited 4. Disabled
Choice 3 was exposed as a disabled Button and was skipped.
The existing ordinary pressed Button and switch remained distinct controls.

This is not proof of a missing native keyboard action or a selected-value
calculation error. The Radio declaration exists, but the predecessor
Web projection and ordinary roving grant do not compose with it.

## Opt-in Radio group

```sh
scripts/web-anchor-flow27.sh --radio-group-candidate "$pin27" "$new_evidence"
```

Select `web-radio-group` or `web-font-radio-group`. Declare the Radio
composite with checked On or Off on every direct member, name the
horizontal Row with `describe_label`, and explicitly opt the completed
group into `describe_roving_tab(entry)`. No new declaration API is needed.
The caller retains checked state, the preferred entry, focus-owned
direction commands and activation. The engine does not infer selection
from focus or synthesize a click.

The successor extends the existing accepted roving membership only for
a named horizontal Row of direct ordinary Button actions that all declare
Radio with checked On/Off and at most one On member. This is a qualified
base, non-overlay group with an admitted member, not a general mixed,
nested, custom, scrolling or all-disabled Radio group. A group without
the roving declaration is deliberately unchanged. Duplicate or mixed
roles, mixed/unset check states, multiple checked members and unsupported
structures do not promote to a radiogroup. The independent legacy
`describe_radio` form is not qualified by this successor.

The one direct Scene test passed both declaration modes. For the explicit
group, Tab entered at its current preferred member and left the group in
both directions. Explicit focus and Right/Left/Home/End still moved
between real controls while only Enter activated. Disabling the checked
member removed its control route and the group chose the first admitted
member as its entry. A mixed group restored sequential ordinary Tab.
The unmarked mode retained its original Tab sequence.

One compiled Wasm SHA-256
`76ebdd09a364dcaef15ed023be8a64d84dfb0575f37f0d8b8f5ebe3d7709c0d1`
ran on both binders. Four actual Chrome explicit-group contexts exposed
one named horizontal radiogroup owning all four Radio controls. The
disabled Radio remained in the accessibility tree but not in the
sequential focus order. After clicking Choice 2, both the DOM and
Chromium AX exposed checked true only on Choice 2, false on the other
three; none used aria-pressed. A pointer attempt on the disabled member
did not activate it. Independent Right/Left/Home/End trials from
Choice 2 focused 4/1/1/4 respectively, delivering four commands while
checked selection and activation count remained Choice 2 and one.
The actual accepted focused Button mask was 60.
Tab and Shift+Tab entered and left at the single correct entry, with
the ordinary Button and Toggle retaining their roles and actions.

The same strict contexts toggled the explicit declaration, introduced
a plain Button, Mixed check state and multiple checked members, and
then restored them. Each invalidation removed stale radio role,
checked and sequential-exclusion state from existing reused proxies
and resumed ordinary navigation. A disabled checked Radio kept its
accessible checked state and name, while the first enabled Radio
became the single Tab entry. Re-enabling restored the preferred entry.
The host rejected ten malformed typed group relations in each strict
context. Four unmarked current-producer contexts retained the
predecessor outcome, including its intentionally unqualified Radio
projection; the ordinary pressed Button and switch were unaffected.

### Mixed readers

The same group-owner plane now carries a distinct Radio group member
record for the complete validated set including disabled members.
The existing roving Tab plan and real controls determine focus and
activation; the record does not add a route or proxy. Existing wire
roles and record widths remain unchanged, but the accepted record set
is extended. The predecessor host explicitly refused the new opted-in
records before exposing controls in four actual contexts. With no
roving declaration, that same old host and new Wasm remained functional
with the preceding behavior in all four contexts.

The new host also ran the retained predecessor Radio Wasm, both
declaration modes, on both binders and graphics backends (8/8).
The separate retained [ordinary roving group](../roving-tab27/README.md)
also passed all four contexts with the new host, preserving its actual
entry, exit, membership and ordinary controls.

No previous profile is changed. This qualifies the stated direct
Scene and Web contract, not native platform accessibility bridges,
physical assistive technology, standalone legacy radios, or a general
Radio group without an explicit roving declaration.
