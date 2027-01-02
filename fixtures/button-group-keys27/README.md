# Explicit button directions and ordinary group membership

This qualification uses actual ordinary Buttons under a named Group.
Each enabled member declares unmodified Left, Right, Home, and End via
`View.on_key`. The consumer's command only requests focus using an
existing member ID. Activation separately changes the pressed member and
increments an activation counter. The third member is disabled. A second
named ordinary Group has no directional bindings.

Run the direct Scene and measured Web fixture on Blood 0.0.27:

```sh
scripts/web-anchor-flow27.sh --button-group-keys "$pin27" "$new_evidence"
```

The runner reclaims its private build stage on exit. The optional new
evidence directory retains the compiled sites and actual observations.
The exact predecessor profiles are `web-select-field-meta` and
`web-font-select-field-meta`. The two binders share one Wasm (SHA-256
`2f5466a8ea3878b6b7b264c674df8d488d1a3493e67b4f5c0d7f9bd3c3f44145`).

## Predecessor observations

The direct Scene fixture on the ordinary profile executed 1/1.
After entering the group and activating member 2 once, a sequential
Right, Left, Home, End journey focused members 4, 2, 1, 4 respectively.
All four bindings executed, the disabled member was skipped by the
consumer's explicit commands, and selection and activation stayed at
member 2 and one activation.

The actual Chrome fixture recorded the result in all four contexts
(ordinary/registered-font binder × Canvas 2D/WebGPU). A pointer click
on member 2 activated and selected it once. Each direction trial started
from member 2 to isolate the routes.

| Plain key | Direct target from member 2 | Web focus | Web event prevented |
|---|---|---|---|
| Right | 4 | 2 | no |
| Left | 1 | 2 | no |
| Home | 1 | 1 | yes |
| End | 4 | 4 | yes |

The two delivered Web commands changed focus, not activation or
selection. The actual focused Button wire mask was 12 (Home and End).
Shift+Right, Control+Home and unowned Up remained unconsumed, with
no additional route or activation. The ordinary unbound group likewise
left Right unconsumed and retained normal Tab navigation.
Both named Groups already appeared in the Chromium accessibility tree,
owning their actual Button children (including the disabled member).
This is not a missing group-name projection.

Ordinary groups remain sequential in the current Scene and browser.
In the browser, forward Tab visited Before, Action 1, Action 2, Action 4,
After, Plain A, and Plain B. Reverse Tab from After focused Action 4.
Naming a Group or declaring directional bindings alone must not
implicitly reduce its Tab membership. A single roving Tab stop would
need a separate explicit navigation contract, not a different role or
an inferred relationship based on selected flags.

This is an observed predecessor difference, not qualification of a
new directional route or a roving-group primitive. The browser runner
asserts its observed predecessor outcome, keeping each independent
condition visible.
