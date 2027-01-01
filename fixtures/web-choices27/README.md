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
these opt-in profiles. The profile names are unchanged; pin the engine commit
and its manifest digest together. To roll back, use the previous revision
`ee47770b42461ae73575dfb9d40f678f3f941998` and restage from a clean archive,
or omit the field and use the original parent profile. Do not edit the
staged JavaScript.

Only the Web projection uses the two previously zero words in a 64-byte
control. Offset 58 encodes editor (1), list (2), multi-list (3) or option
(4, plus checkable 8 and active 16). Options under passive list parents also
use 32 (passive), 64 (multiple) and 128 (disabled owner). The option's existing
parent word identifies that owner. Offset 60 stores a one-based index into
this frame's semantic tree for grouping only. Host roles, flags and native
records do not change. Old readers ignore these words. New readers treat
zeros as legacy controls.

A passive list column still emits only its visible options, not new hits or
controls. The host derives one non-focusable, pointer-transparent semantic
listbox from their admitted parent relation. No extra Press or Tab route is
registered. It is removed when the last option disappears. Conflicting
owner IDs or host bands fail closed; a field can navigate only the current
accepted list. The editor name may label its list; independent passive
list labels and lists with no visible options are not transported.

## Replay

```sh
scripts/web-blood27.sh "$pin27" --choices
# Use the printed "Choice previews" directory and a local Chrome installation.
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" node fixtures/web-choices27/browser.cjs "$out"
```

On macOS arm64 Chrome 159.0.8154.113 headless, all 20 runs passed across
Canvas 2D and WebGPU, 358 and 700 CSS px, and five combinations:

| Wasm | Host | Expected |
| --- | --- | --- |
| Parent | Parent | Down stays native, pressed button |
| Choices | Parent | Same legacy behavior |
| Parent | Choices | Same legacy behavior |
| Choices | Previous choices | No passive owner or extra focus target |
| Choices | Choices | Down, Up, Down and Enter select once and retain focus. Chrome's accessibility tree reports a checked option under a passive multi-select list. |

The browser pair uses the font-capable profile without optional fonts.
Both leaves passed exact staging and the Node host suite. The pristine
checks passed 49/49; the native Web surface suite and passive control
passed 27/27 (one and only one hit for its single option). The browser also checks modifier
and composition event guards, Tab, ordinary buttons, role reuse, conflicting
parents, frame-local index changes, overlay and modal host rules, lost
focus, and last-option removal. These are not physical IME or screen-reader
tests. The overlay/modal check uses synthetic host frames rather than an
anchored panel consumer.

Wasm SHA-256 from this replay:

- Parent: `d25bb2b57e029946b0f5fcbb1b8c29fea3229e2f5d71a6c1a18dda6162781641`
- Choices: `40c4a91e250c24daff8d8ed087bbe16d136c0bb6b01ca7dffd39e98305d4eeaf`
