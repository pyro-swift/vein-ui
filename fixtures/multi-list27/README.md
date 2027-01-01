# Shared multiple-list declaration

The existing Web choices profiles already provide independent checked choices
under a passive `ListBox`. Declare its multiplicity explicitly, rather than
inferring it from checked children:

```blood
v.describe_composite(ui.CompositeSem{role:.Option,checked:.On})
// Finish the containing list declaration.
v.describe_label("Colors")
v.describe_composite(ui.CompositeSem{role:.ListBox,multiple:true})
```

The new `mac-orphan-portal-focus-multiple-lists` leaf adds the same
`CompositeSem.multiple` field and semantic digest used by the existing Web
choices profile. It defaults to false. The same `View` source now compiles on
both qualified profiles without conditional declarations. The existing native
semantic-tree contract is unchanged for prior profiles; this is not a new Mac
accessibility bridge or a claim of physical screen-reader support.

## Replay

```sh
scripts/web-blood27.sh "$pin" --multi-list
# Use the printed Multiple list evidence directory.
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" node fixtures/multi-list27/browser.cjs "$out"
```

The replay uses the unchanged
`web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus` Web leaf.
On macOS arm64 Chrome 159.0.8154.113, all four runs (Canvas 2D and WebGPU at
358 and 700 CSS pixels) passed:

- One passive owner exposes `aria-multiselectable="true"` and owns exactly two
  option IDs, with no new focusable container.
- Two committed checked options coexist. Arrow focus movement does not
  select, Space and Enter toggle the individual committed state, and
  Chromium's accessibility tree reports checked rather than fake selection.
- The ordinary single-select control retains its distinct selected semantics.
- A removed list loses its accessible owner and options. Its sibling stays.

The native Scene validates the same declaration, parent membership, independent
checks, focus changes, explicit list name and a name-only update. The Web
Surface suite passed 27/27, the Mac profile's shared Scene fixture passed
1/1, pristine tests passed 49/49, and the renderer unit test and import-free
Wasm check passed.

The existing Web host does **not** transport the independently declared
name of a passive owner; only the existing related editable field can supply
a name. The replay deliberately demonstrates that negative: the native
semantic-tree label changes from “Colors” to “Favorite colors”, while the
Web list remains unlabeled. The ability to represent a non-editable trigger
relation, name an independent passive owner, and exit a popup scope on Tab
are separate contracts. No synthetic trigger or new hit is added here.

All 73 predecessor profile definitions and patch digests are unchanged.
Rollback selects the predecessor Mac profile and omits the additional field
on that profile; no browser host change is necessary.

Observed Wasm SHA-256:
`3f444a6792ff2cf5c05bcb1cf06d5b08fca28730e91c121db969d6ee962ae074`.
