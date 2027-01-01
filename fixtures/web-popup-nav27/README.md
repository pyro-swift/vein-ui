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
