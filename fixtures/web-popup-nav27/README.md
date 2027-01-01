# Focus-owned popup navigation

The optional `web-hover-focus-choices-lifecycle-popup-nav` profile extends
`web-hover-focus-choices-lifecycle` for [#365](https://github.com/pyro-swift/vein-ui/issues/365).
A non-editable button can declare plain Up, Down, Home and End using
`View.on_key`. The currently confirmed, admitted focused button advertises
only its bound keys in control-word bits 8–11. Bits 0–7 retain their existing
choice meanings. The host accepts those keys only from the exact accepted,
enabled DOM focus owner and delivers them through the existing key event.
It does not infer popup behavior from a button's label or invent an action.

The application still owns opening, focusing, selecting, skipping disabled
items and closing. Ordinary buttons, active overlay arrow navigation, composite
keys and editable suggestion routes retain their accepted-frame paths. Modified
or composing keys are not claimed by the new route. Rejected frames revoke
navigation authorization until a subsequent successful synchronization.

## Replay

Use fresh stages from the same Blood 0.0.27 pin. These builds use the public
preview entry point, copying the verified stage host unchanged.

```sh
scripts/web-blood27.sh "$pin" --popup-nav-parent
scripts/web-blood27.sh "$pin" --popup-nav
# Set PARENT and CANDIDATE to the respective printed stage roots.
# Set CHROME and PLAYWRIGHT_MODULE to local installed paths as needed.
node fixtures/web-popup-nav27/browser.cjs "$PARENT" parent
node fixtures/web-popup-nav27/browser.cjs "$CANDIDATE" candidate
```

To exercise both cross-version controls, make a disposable replay directory:

```sh
REPLAY=$(mktemp -d)
cp -R "$PARENT/parent" "$CANDIDATE/candidate" "$REPLAY/"
cp "$PARENT/parent.sha256" "$CANDIDATE/candidate.sha256" "$REPLAY/"
# Old host with new Wasm, and new host with old Wasm, respectively.
cp -R "$REPLAY/parent" "$REPLAY/control"
cp "$REPLAY/candidate/surface.wasm" "$REPLAY/control/"
cp -R "$REPLAY/candidate" "$REPLAY/compat"
cp "$REPLAY/parent/surface.wasm" "$REPLAY/compat/"
for lane in control compat; do
    (cd "$REPLAY/$lane" && shasum -a 256 *) > "$REPLAY/$lane.sha256"
done
node fixtures/web-popup-nav27/browser.cjs "$REPLAY" parent,candidate,control,compat
```

## Observed results

Blood 0.0.27 (`635fdfc3b31d20361847ba01d5da6d3fd8193937`), macOS arm64,
Chrome 159.0.8154.113, 358 CSS px viewport. Both Canvas 2D and WebGPU ran the
same Wasm application and all four lanes passed their distinct expectations:

- Parent: closed Down and open Home/End did not dispatch. Existing arrows
  and Enter still worked.
- Candidate: closed Down opens and focuses the first item; Home/End select
  the corresponding focus boundary; arrows skip disabled items. Escape
  restores trigger focus; Enter commits exactly once. Wrong focus and detached
  controls do not claim keys; paint refusal invalidates the stale route, and an
  accepted resize restores it.
- Mixed host/Wasm controls: each retains the parent's behavior. Neither side
  alone enables the new route.

The independent native Scene probe and existing Surface suite passed 27/27 in
the parent and 28/28 in the candidate (including the new wire-mask probe).
The pristine control passed 49/49 and the Web renderer unit test passed.
Browser controls also cover ordinary button activation, Tab, plain text
editing, editable suggestions and synthetic composition/modifier guards.

Only one profile is added. All 70 predecessor profile definitions and their
patch hashes are unchanged. Roll back by selecting the exact predecessor
profile, without changing any app declarations. The font and draw-measure
branches are not qualified for this route. Native physical input, actual IME
sessions, and screen reader interaction were not exercised.

## Leaving an anchored popup on Tab (#372)

This [follow-up](https://github.com/pyro-swift/vein-ui/issues/372) tests a
focused overlay option, not an editable field or a trigger that keeps focus.
The fixture binds both directions to the same close action as Escape:

```blood
v.on_key(.Tab,ui.Mods{},.Close)
v.on_key(.Tab,ui.Mods{shift:true},.Close)
```

The reducer dismisses the panel and calls `cmds.focus(trigger_id())`. It
neither selects an option nor names the next or previous control. The browser
owns that order. A dialog takes precedence even if its options also bind
Tab to dismissal. The Surface uses the Scene's existing read-only
`ui.tab_focus` target for that conflict and issues a focus action instead of
running the close command. Modal buttons without a conflict receive Tab
normally.

```sh
scripts/web-blood27.sh "$pin" --popup-exit-parent
scripts/web-blood27.sh "$pin" --popup-exit
# Use the respective printed stage roots and installed Chrome and Playwright as above.
node fixtures/web-popup-nav27/browser.cjs "$BASELINE" baseline
node fixtures/web-popup-nav27/browser.cjs "$EXIT" exit
```

The parent is `web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus`.
It can deliver a Tab directly to the Scene in a native replay. In the browser,
the host treats Tab as a change in keyboard modality, not a named key sent
to the app. An option blur cannot distinguish forward traversal, reverse
traversal and a pointer transfer. Keeping focus on the trigger would change
the interaction being tested.

The opt-in `web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus-tab-exit`
profile projects explicit owned Tab and Shift+Tab in bits 12 and 13 of the
existing control word. The Web host sends key 9 only for the focused,
enabled overlay button with that direction bound, or for traversal within a
modal. It allows the original browser Tab to continue only after the previous
option has detached and the accepted base focus matches the active DOM node.
A rejected frame, disabled trigger or repeat cannot complete that handoff.
Use the exact parent to roll back. No existing profile or ABI size changes.

Headless Chrome 159.0.8154.113, macOS arm64, Blood 0.0.27. Both Canvas 2D
and WebGPU produced these focus transitions:

| Starting point and key | Parent | Tab exit |
| --- | --- | --- |
| Alpha, Tab | Gamma, still open | Choose then After |
| Gamma, Shift+Tab | Alpha, still open | Choose then Before |
| Alpha in dialog, Shift+Tab | Document body | Gamma; Tab wraps to Alpha |

The transient Choose focus and single external arrival are observed DOM
events. Both dialog variants wrap in both directions. The disabled Skip
button is bypassed. Picks and selection do not
change. The replay also covers unbound overlays, Escape, detached options,
disabled and removed triggers, and refusal of the dismissal frame followed
by recovery without replaying Tab. Both builds passed 49 pristine tests,
28 native Scene/wire/Surface tests and the renderer unit test. Native OS
traversal, other browsers and modal text inputs are not qualified here.
