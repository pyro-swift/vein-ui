# Accepted Web choice owners

`web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus-tab-exit-select-only`
extends the existing Tab-exit Web leaf with the [select-only declaration](../select-only27/README.md)
and an optional semantic-owner plane. Ordinary buttons, real editable
comboboxes, focus and Tab traversal retain their existing routes.

A real select-only button declares `CompositeSem{role:.SelectOnlyComboBox,
expanded,controls}`. Its closed DOM role is combobox with
`aria-expanded="false"`. An accepted open list supplies the actual control
relationship. While a non-modal backdrop covers the trigger, its current
accepted semantic-only owner is exposed without a focusable or actionable
DOM control. Only its real option controls receive focus and actions.

An explicitly named passive list uses its own `View.describe_label` name.
The actual editor or select-only trigger can name its list when no explicit
list name is declared. The existing `ListBox.multiple` and option
`checked` semantics are unchanged.

## Optional preview binder

The frame header's previously zero word 26 gives the optional record count.
Every record reuses the existing 64-byte `A11yNode` layout and its UTF-8
name offsets. In this separate plane the reserved field distinguishes
`SEM_SELECT_ONLY`, `SEM_COVERED_SELECT_ONLY`, and
`SEM_PASSIVE_LIST_NAME`; the pad holds the current frame-local list index.
These records are never appended to `Surface.controls` or input hits.

Bind the public `Surface.copy_semantic_owners` with the same thin wrapper
as the other preview planes:

```blood
@export("read_surface_semantic_owners")
pub fn read_surface_semantic_owners(handle:u64,mut out:[ui.engine.A11yNode])->u32 {
    let .Some(s)=std.hot.try_box_take<State>(handle) else {return 0u32}
    defer {std.hot.box_put<State>(handle,move s)}
    s.surface.copy_semantic_owners(mut out)
}
```

A zero count performs no optional plane copy and requires no export. Existing
readers ignore the new count and export; an old Wasm module produces zero
and retains the legacy host behavior. A nonzero count requires a complete
copy, valid UTF-8 ranges, unique semantic IDs, and a consistent accepted
list/option relation. Two distinct select-only owners cannot name the same
list index. Invalid candidate frames do not publish a partial accessibility
update. No bytes in the names plane are repurposed as binary metadata.

## Replay

```sh
scripts/web-blood27.sh "$pin" --choice-owners
# Set OUT to the printed Choice owner previews directory.
cp -R "$OUT/parent" "$OUT/control"
cp -R "$OUT/candidate" "$OUT/compat"
cp "$OUT/candidate/surface.wasm" "$OUT/candidate/index.html" "$OUT/control/"
cp "$OUT/parent/surface.wasm" "$OUT/parent/index.html" "$OUT/compat/"
for lane in control compat; do
    (cd "$OUT/$lane" && shasum -a 256 *) > "$OUT/$lane.sha256"
done
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" node fixtures/choice-owners27/browser.cjs "$OUT"
```

The independent fixture uses a true button, actual editable field, popup
options, and a stand-alone passive list. The parent uses the same application
without the new declaration or optional export.

Observed on macOS arm64, Chrome 159.0.8154.113:

- Parent, old-host/new-Wasm, and new-host/old-Wasm: all six 358 CSS-pixel
  viewport runs passed (Canvas 2D and WebGPU). No new trigger role, action,
  or covered control appeared.
- Candidate: all four runs passed at 358 and 700 CSS-pixel viewports on both
  backends. Actual DOM and Chromium accessibility-tree relations stayed
  consistent, including explicit names, genuine editor fallback, independent
  option checks, pointer and keyboard opening, covered owner without an
  action, exact same-length name changes, popup replacement, Escape, Tab
  traversal, and modal isolation.
- The fixture's intentional malformed binder responses (short copy, wrong
  list index, invalid name range, duplicate ID) retained the previous
  accepted relation and recovered after a real surface resize. A separate
  actual-Wasm-frame counterexample verifies that two different covered
  owners cannot reference the same accepted list. A controlled paint refusal
  likewise retains the previous DOM state.
- The native Web Surface/record suite passed 27/27 and pristine checks passed
  49/49. Both Wasm modules were import-free. The final review changed only
  engine host/window JavaScript; the actual compiled Blood tree was byte
  identical, and the unchanged Wasm was replayed with the exact final host.

The candidate does not qualify a Mac native AX bridge, physical screen-reader
interaction, or other untested platform profiles. All 77 preceding profiles
and patch digests are unchanged. To roll back, select the preceding Tab-exit
leaf and omit the new declaration and optional binder.

Observed asset SHA-256 digests:

| Asset | SHA-256 |
|---|---|
| Parent Wasm | `39d1ddb41a319bc62356cec095d02ae8329f910dd556d5dd20a449bcf677dfa8` |
| Candidate Wasm | `0bfcbf347ce70518d7493918adc853b95687dfde6dc35f6d3b180c88b6381395` |
| Candidate host.js | `c8be800a2d4265eb1d1f9a767bde2c6bbbcdbe6fd2440a36cf2b6108690b498f` |
| Candidate window.js | `257a5ab53ab7522a02e741bcb6ed24506c8879dd5525185610863574066e503c` |
