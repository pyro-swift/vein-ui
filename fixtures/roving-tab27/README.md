# Explicit roving Tab entry

For a named ordinary Row or Col of direct leaf Buttons, declare
`View.describe_roving_tab(entry)` after closing the group. The entry is
a canonical Button ID supplied by the caller, independent of selection.
Focus-owned directions still use ordinary `View.on_key` bindings and
focus commands; a focus move does not activate or select a Button.

```blood
let row = v.open_row("commands", ui.Box { w: .Fill, h: .Hug })
v.button_box("first", "First", .Fill, .Fixed(32.0), style, .ActivateFirst)
v.on_key(.Right, ui.Mods {}, .FocusSecond)
v.button_box("second", "Second", .Fill, .Fixed(32.0), style, .ActivateSecond)
v.on_key(.Left, ui.Mods {}, .FocusFirst)
v.end(move row)
v.describe_label("Commands")
v.describe_roving_tab(app.entry)
```

The caller may update its preferred entry when it moves focus or activates
a member. While a member actually holds focus, that member is the single
effective sequential stop; both Tab directions leave the group. On
re-entry, the caller's current preferred member is used if admitted, or
the first admitted member if the preference is missing, retired or
disabled. All other admitted Buttons retain their existing pointer,
keyboard activation and explicit focus routes.

This opt-in is limited to ordinary named direct leaf Button groups
with visible eligible members in base, non-overlay frames. Nested or
mixed groups, scroll/list ancestors, specialty/typed controls,
duplicate declarations, and unsupported visibility or geometry do not
claim the new traversal policy. No members means no extra Tab stop.
A named Group without this declaration retains its existing sequential
behavior. No toolbar role, automatic direction policy, or inferred
selection is introduced.

## Qualification

```sh
scripts/web-anchor-flow27.sh --roving-tab "$pin27" "$new_evidence"
```

Select `web-roving-tab` or `web-font-roving-tab`. The runner reclaims
its private build stage; its optional evidence directory retains the
two actual browser sites and logs. No native platform profile changes.

The direct Scene fixture on the ordinary Web profile passed 1/1. It
tests real Tab and Shift+Tab entry and exit, explicit focus of an
otherwise excluded control, focus-only directional transfer, deliberate
activation, disabled/missing/removed entry fallback, reordering, no
eligible members, and removal of the declaration. It uses the same
accepted Tab vector as the normal Scene route, not a second focus order.

One shared Wasm SHA-256
`502c31e605cb831a00475eaae87a32677ee7fb28a81f5aa0cceb7d25e6bffe5d`
ran in four actual Chrome contexts (ordinary/registered-font binder ×
Canvas 2D/WebGPU). Initially selection was Action 1, while the declared
entry was Action 2. Both Tab directions used Action 2 as the single
entry. Explicitly focusing Action 4 without changing the preferred
entry changed the effective stop to Action 4; Shift+Tab left the group
and re-entry restored Action 2. Right then moved focus to Action 4
and updated the caller's entry, keeping selection and activation
unchanged. Tab and reverse Tab left and re-entered at that member.
The separately requested Enter and pointer activations fired once each.

The same journey verified disabled-member fallback, missing preference,
keyed reorder preserving the actual DOM node, removal retiring the
proxy, disable-all/restoration, and toggling the declaration off and on.
The ordinary neighboring Group retained its two independent tab stops.
The Chromium accessibility tree retained the original Group and Button
names and roles, including the disabled member. Nine malformed projected
relations per browser context were rejected before host sync.

The actual initial wire marked Action 2 as the only stop among the
three enabled Buttons. The accepted focus change to Action 4 marked
it as the only stop instead. The existing field and direction planes
are unchanged. A new typed group-owner kind carries the admission
of each member and its current sequential eligibility; the existing
host Group/real control identities validate the complete member set.
The browser uses its normal Tab traversal over those admitted
tab-index attributes, without new controls or a browser traversal list.

### Mixed reader behavior

The predecessor host explicitly refused the new opt-in owner records
before projecting controls in all four browser contexts. This is an
accepted-record-set change, not wire compatibility for new producers
on old hosts. Existing profiles remain unchanged.

The new host with the retained predecessor Wasm passed the preceding
[button directions](../button-group-keys27/README.md) fixture in all four
contexts, including existing plain horizontal routes, sequential
ordinary Group, slider directions, and overlay Tab exits. Replay that
direction against retained predecessor evidence:

```sh
node fixtures/button-group-keys27/browser.cjs "$old_evidence/ordinary" --strict --host-override "$new_evidence/ordinary"
node fixtures/button-group-keys27/browser.cjs "$old_evidence/font" --font --strict --host-override "$new_evidence/font"
```

This qualifies direct Scene and actual Web behavior in the bounded
ordinary base group contract. Native accessibility bridges, physical
assistive technology and other platform profiles are not qualified.
