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
`web-font-select-field-meta`. The original predecessor witness, before adding the successor controls,
used one Wasm shared by both binders (SHA-256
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

| Plain key | Declared target from member 2 | Web focus | Web event prevented |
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

## Explicit base Button directions

```sh
scripts/web-anchor-flow27.sh --button-group-keys-candidate "$pin27" "$new_evidence"
```

Select `web-button-directions` or `web-font-button-directions`. Existing
`View.on_key(.Left, ui.Mods{}, ...)` and Right declarations are sufficient.
The grant is observed only on the accepted, enabled focused ordinary base
Button, not its named Group, a list option, or the inactive members.
Actual sliders retain their existing distinct direction transport.

The successor reuses the mutually exclusive base interpretation of the
existing high navigation bits. In an overlay these bits continue to
mean Tab and Shift+Tab exit. There are no new routes, controls, wire
exports, or traversal lists. Native declarations, ordinary Tab ordering,
and existing profiles remain unchanged.

The successor's actual direct Scene fixture passed 1/1. One compiled
Wasm, SHA-256
`4a16107cb843be583918c743a9d3da837e4077c4d98b16be1341a50e72c2cbfd`,
served both Web binders. In all four actual browser contexts, independent
Right, Left, Home, End trials from member 2 focused 4, 1, 1, 4 respectively.
Only these declared plain directions were consumed; all four commands
executed exactly once and activation count and selected member remained
one and member 2. The accepted focused Button's wire mask was 60, and
the other three members' masks were zero.

The browser tests also retained the actual named Group/Button tree,
disabled-member skip, sequential Tab traversal, unbound ordinary Group,
modifier and unowned key passthrough. Revoking all bindings on the same
focused Button removed its grant. Keyed replacement disconnected the
old proxy and a newly admitted member could move focus. A real slider
still went 3→4→3 by its own directions. A nonmodal panel's button
declared both horizontal directions and both Tab exit bindings; its
horizontal keys remained unconsumed and both Tab directions closed
the panel. This specifically guards the exclusion of overlay bits from
the new base direction meaning.

### Mixed readers

Old host with new Wasm remained functional in all four contexts. It saw
the base mask 60 but still ignored Left and Right and retained normal
Tab traversal. Its overlay Tab exit and slider controls remained valid.
Old host behavior is not an assertion of support for the new routes.

New host with retained predecessor Wasm preserved the original group
journey in all four contexts. Replay with the original evidence:

```sh
node fixtures/button-group-keys27/browser.cjs "$old_evidence/ordinary" --host-override "$new_evidence/ordinary"
node fixtures/button-group-keys27/browser.cjs "$old_evidence/font" --font --host-override "$new_evidence/font"
```

The unchanged predecessor window decoder was verified byte-identical.
The retained [select-only metadata](../select-field-meta27/README.md)
fixture also passed all four contexts with the successor host, including
its real covered list, option focus, Escape, ordinary entry, and malformed
owner rejections.

This qualifies plain base Button directional delivery on Web only.
Overlay Left/Right, a single roving Tab stop, and a native accessibility
bridge are outside this slice. A named ordinary group does not become a
toolbar or automatically change its traversal policy.
