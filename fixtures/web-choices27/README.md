# Web list ownership and field keys on Blood 0.0.27

A focused, editable `TextEntry` with `expanded: true` and `controls` naming a
projected `ListBox` receives plain Up/Down through the existing key handler.
The application chooses the active item, handles Enter and owns selection.
The host never steps or commits a value itself.

Use `web-hover-focus-choices` or `web-font-hover-focus-choices` instead of its
corresponding `-focus` parent. For example, in a disposable staged workspace:

```sh
python3 scripts/stage-blood27.py "$ws" web-font-hover-focus-choices --from web-font-hover-focus
```

Declare `ListBox.active` by direct option ID and set `multiple: true` for a
multi-select list. Options with checked On/Off expose `aria-checked`; others
expose `aria-selected`. The new field defaults to false and only exists in
these opt-in profiles. To roll back, omit it and stage the parent from a
clean archive. Do not edit the staged JavaScript.

Only the Web projection uses the two previously zero words in a 64-byte
control. Offset 58 encodes editor (1), list (2), multi-list (3) or option
(4, plus checkable 8 and active 16). Offset 60 stores a one-based index into
this frame's semantic tree for grouping only. Host roles, flags and native
records do not change. Old readers ignore these words. New readers treat
zeros as legacy controls.

A list must itself be projected. A non-clickable column with a single
button emits only the button. The native control verifies its parent and
membership survive; the browser does not invent a focusable list or route
keys to a missing owner. Passive list exposure remains open.

## Replay

```sh
scripts/web-blood27.sh "$pin27" --choices
# Use the printed "Choice previews" directory and a local Chrome installation.
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" node fixtures/web-choices27/browser.cjs "$out"
```

On macOS arm64, Chrome 159.0.8154.113 headless, both Canvas 2D and WebGPU,
358 and 700 CSS px, all 16 runs matched these expectations:

| Wasm | Host | Expected |
| --- | --- | --- |
| Parent | Parent | Down stays native, pressed button |
| Choices | Parent | Same legacy behavior |
| Parent | Choices | Same legacy behavior |
| Choices | Choices | Down, Up, Down and Enter select once and retain focus. Chrome's accessibility tree reports a checked option under a multi-select list. |

The browser pair uses the font-capable profile without optional fonts.
Both leaves passed staging and the Node host suite. The native Web surface
suite and passive control passed 27/27. The browser also checks modifier
and composition event guards, Tab, role reuse and lost ownership. These
are not physical IME or screen-reader tests.
