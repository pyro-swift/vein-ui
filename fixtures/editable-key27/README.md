# Explicit empty-field Backspace

The existing focused-field binding can handle a plain Backspace when a
single-line editor has no text to delete:

```blood
v.field("entry","Entry",s.value,ui.FieldSpec{}){move t=>.Change(move t)}
if s.value=="" {v.on_key(.Backspace,ui.Mods{},.EmptyKey)}
```

A direct native View already delivers this declared key. On the exact
`web-common-roles` predecessor, Chrome delivered an empty Backspace through
the editor's beforeinput path instead, without the bound message. Both
Canvas 2D and WebGPU reproduced the difference. The generic masked key
listener is not a declaration of an owned Web editor command.

The opt-in Web projection advertises reserved control bit 14 only for the
admitted focused editable field, a current exact key binding, and zero
value and selection. The host checks the current accepted focus owner,
actual empty DOM value, collapsed selection, and absence of modifiers,
repeat, or composition before preventing default and sending the existing
named key. A nonempty field keeps its normal browser editing path. The
old reader ignores the spare bit, and the new reader does not forward it
for legacy modules that omit it.

The two combined profiles are:

| Profile | Predecessor |
|---|---|
| `web-common-roles-editable` | `web-common-roles` |
| `web-font-common-roles-editable` | `web-font-common-roles` |

Composition start/end are subscribed through standard DOM events. Chromium
does not provide native `oncompositionstart` and `oncompositionend`
input handler properties: the independent [probe](composition-property.cjs)
observed no property callbacks for actual composition start, update and
commit. The new editor removes the two listeners when its control is
retired or the surface is torn down. A further real Chrome control deleted
the last preedit character without emitting compositionend. With listeners
alone, a following ordinary character appeared in the DOM but was lost on
blur. The qualified editor settles only when an actual non-composing
backward-deletion input has returned to its synced value. It does not
synthesize compositionend or infer an end from elapsed time.

Both also support the independent [editable list capability](../editable-choice27/README.md)
on reserved bit 15. Earlier profiles remain unchanged. They retain the
existing partial field reveal behavior, not full clipped field reveal.

## Replay

```sh
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" \
  scripts/web-common-roles27.sh --editable "$pin"
```

The runner checks the two exact staged [Blood 0.0.27](../../docs/blood27.md)
profiles, builds the ordinary measured module, and reuses it for the font
profile only after verifying identical compilation inputs. The host files and registered font come
from their respective exact profiles. It exercises the real browser
editor, both rendering backends, and the existing editable list fixture.
The default editable replay also stages the old ordinary reader and runs
its key controls with the new module (no additional compilation). The
reverse mixed control, the new reader with the earlier parent module,
was verified separately using the parent specimen in
[legacy_view.blood](legacy_view.blood) and
[legacy_index.html](legacy_index.html); the default replay does not rebuild
that parent module. The scratch workspace is retired on exit; an optional
artifact directory keeps the rendered pages and their hashes.

## Recorded result

Mac arm64, Chrome 159.0.8154.113: eight key journeys (both profiles, both
renderers, explicitly bound and masked controls) and eight editable-list
DOM/AX journeys (358 and 700 CSS pixels) passed. Both mixed readers passed
their four key controls without enabling the new command. Native-compiled
View/Surface tests passed 3/3, and both JavaScript unit suites passed.

The bound journey observed one prevented empty keydown without beforeinput,
ordinary nonempty deletion through beforeinput, and no extra command from
repeat, modifiers, composing events, a read-only or disabled field, or a
detached editor. Real composition updates did not mutate committed text;
commit and the later ordinary character each edited exactly once. The
character survived blur and refocus. A subsequent genuine composition
committed normally. The unit test also delivers a late compositionend
without a duplicate edit. Actual listener counts went from one per event
to zero on retirement and teardown.

Draw and Hug widths were 81.77px (actual system-medium face) and 79.8305px
(actual loaded Figtree 500), agreeing with the respective Canvas reference.
Both profiles use the same Wasm module
`a1c802a5f1280a975b9cdf90d6c8230457ec02cf8cf305980672627ec495a881`
and exactly the existing two measured-text imports. The composition fix
changes only JavaScript and preserves that module.

This is browser input and DOM accessibility projection evidence, not
physical device IME or screen-reader testing. A generic masked observer,
arbitrary modified shortcut, multiline field, and automatic app-specific
empty-draft behavior are outside this contract.
