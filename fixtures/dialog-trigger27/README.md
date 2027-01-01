# Declared dialog names and typed popup triggers

This diagnostic separates accessible names, trigger relationships and hit routes
from the accepted modal policy. It uses two independently keyed anchored
dialogs, two ordinary trigger buttons and an unrelated expanded button.
There are three modes: non-modal passive dialog, modal passive dialog, and
non-modal dialog with an independent panel action.

On Apple silicon, with the checked Blood 0.0.27 pin and installed Web linker,
Chrome and Playwright:

```sh
scripts/dialog-trigger27.sh "$pin27" "$new_evidence"
```

The runner verifies the pin, uses a private disposable build stage, and
reclaims it on exit. The evidence directory must not exist. It retains the
native output, both browser transcripts and independently hashed browser sites.
Use the retained sites for a strict capability replay without compiling again:

```sh
node fixtures/dialog-trigger27/browser.cjs "$new_evidence/site" --require-name --require-trigger
node fixtures/dialog-trigger27/browser.cjs "$new_evidence/font-site" --font --require-name --require-trigger
```

The historical profile IDs used by this runner remain fixed. On Blood
0.0.27 source 635fdfc3b31d20361847ba01d5da6d3fd8193937:

| Scope | UI SHA-256 |
|---|---|
| Native accepted modal authority | `67fe9865e303d6a7b133d88d927a14a4840803081216e843a094d9417e9ad23d` |
| Web ordinary combined authority and preferred fit | `42345067903784363b3854380537a7edca47ca487980383ad9fd7a073a6a08ed` |
| Web registered-font combined authority and preferred fit | `bcc08e5106ef3139361384cb01000c9e8905d44c8371f24ae6299c8169dd29c7` |

The native direct Scene checks passed 2/2, including accepted replacement,
stale routes, stable-key reuse with a new generation, and rejection of both
retired and unpresented actions across a dropped replacement. The native
semantic tree retains the authored names.

Chrome 159 passed the real open, independent panel click, replacement,
close, reopen and focus controls in all twelve ordinary/font, Canvas 2D /
WebGPU, and mode combinations. The compiled Wasm was shared across the two
host binders (SHA-256
`2ee1aa01e32457e720bfc0b2d4ed80c8acf45598cf2510c99dde34a8722be090`).
Neither declared dialog name nor a typed popup trigger requirement passed
(0/12 each):

- The passive non-modal dialog has no projected Dialog role.
- The modal wrapper is named "Dialog" instead of its declared name.
- The independently actionable panel is projected as a button bearing its
  declared name, not as a dialog.
- Real controls open and close the panels, but the ordinary expanded marker
  alone cannot distinguish a closed popup trigger from an unrelated button.

The default runner is observational for these two unsupported capabilities,
not a green qualification for dialog names or typed triggers. The explicit
strict switches fail on those missing capabilities. Physical assistive
technology, other hosts and modal pointer behavior are outside this witness.

## Opt-in typed declaration and Web projection

Select `ui.CompositeSem{role:.DialogTrigger,expanded,controls:dialog_id}`
on a real named action. A closed trigger retains its popup type and explicitly
reports the closed state; it has no accepted controls target. An expanded
trigger must declare the exact anchored Dialog. An ordinary expanded button
remains ordinary. A wrong target is rejected rather than supplied with a
fabricated popup.

The additive profiles ending in `-composed-action-reveal-dialog-trigger`
share the portable declaration patch. The ordinary and registered-font Web
profiles also project declared names and the current admitted relationship
through the existing strict group-owner plane (kinds 6 and 7). No new ABI
plane, export, action, hit or keyboard stop is introduced. A named passive
non-modal dialog is a semantic container for its actual admitted controls.
An independently actionable dialog panel retains its single real button
route. A confirmed modal dialog uses the existing modal container with its
declared name, rather than adding a second dialog role.

```sh
scripts/dialog-trigger27.sh "$pin27" "$new_typed_evidence" --typed
# Reuse the paired native proof if only the Web profile changed:
scripts/dialog-trigger27.sh "$pin27" "$new_web_evidence" --typed --web-only
scripts/dialog-trigger-native27.sh "$pin27" "$new_native_evidence"
```

The latter gate explicitly retains the old native modal-route failure of the
selected native predecessor. It independently qualifies both non-modal modes
and accepted/dropped replacement on the typed successor. The historical
native modal-authority profile in the first section is unaffected.
Native host accessibility actions and OS-level popup relationships are not
qualified by these logical native tests.

The exact cumulative candidate postimages are:

| Scope | UI SHA-256 |
|---|---|
| Native field, composed action reveal and typed dialog declaration | `790b6b0b22c1f7af3297ec83c85525a4074cdbfe33971aaa0a9d15a49196f95e` |
| Web ordinary typed dialog | `bcea97e3fc3478d5144fff42cf1350e4a9fa39f02ebb35d2f1540587b70c350e` |
| Web registered-font typed dialog | `46af10dbde3f2e5270deaba80acd25fa1caed637a820ed1ef205ad94c543872a` |

Chrome 159 accepted every declared name and typed trigger requirement in
12/12 real journeys, including distinct actual keyboard activation of the
actionable panel and the trigger, exact accessible parent/child roles,
replacement, dismissal, reopened key, unrelated expanded control and
malformed declaration. Wasm SHA-256:
`1425a723a2c7c07b15cd855eb7041ee27a0f147e35fa7b25125465b3443d8de9`.
Four additional journeys retained the real editor when the dialog had only
a composite child (no dialog owner record), including editing, replacement
and dismissal. The same live trigger also changed from a typed dialog button
to an open select-only combobox, then an ordinary expanded button and back,
preserving the new popup's real list relationship and clearing obsolete
attributes. The host refused 30/30 malformed or stale wire records,
including an unreferenced dialog owner with only composite children,
duplicate legacy records on the extended plane without a group, and two
contradictory popup types assigned to the same action.
Both exact predecessor host readers refused the new typed records at startup,
before exposing any controls. The new readers also ran all twelve control
journeys with the retained historical untyped Wasm without inventing typed
relationships or changing the historical dialog names. On the independent
ordinary-group Wasm (SHA-256
`0d5c6cdf6ebdc7be873ea5d6182bc41b5801c313f4ab18d18638e50605fe3619`),
the new host also passed eight group/choice journeys and 56 malformed
ordinary-group refusals. The old group-reader negative remained a refusal.

The extended plane copies legacy select-only records only when a passive
group projection exists. A dialog-only extension must not hide records
from the original semantic-owner plane. The retained failure specifically
showed an accepted browser frame with an ordinary expanded button in place
of the actual select-only combobox: the Wasm correctly supplied the
select-only and named ListBox records on the original plane while the
extended plane contained only the other closed dialog trigger. The fix
selected the original records when no group was admitted. All 432 non-host
UI files per binder, generated IR and Wasm were unchanged between that
failed replay and the final host-only qualification.

To check the latter mixed reader direction on the retained historical sites:

```sh
node fixtures/dialog-trigger27/browser.cjs "$old_evidence/site" --host-override "$new_typed_evidence/site/host.js"
node fixtures/dialog-trigger27/browser.cjs "$old_evidence/font-site" --font --host-override "$new_typed_evidence/font-site/host.js"
```

The semantic owner qualification is limited to one explicit, accepted
anchored dialog scope, with a declared name and actual admitted control
witnesses. Nested or multiple scopes, dialogs without
control witnesses, arbitrary composite descendants, real assistive technology
and physical native host input are not generalized from this result. No
prior modal/input authority or existing profile is redefined.
