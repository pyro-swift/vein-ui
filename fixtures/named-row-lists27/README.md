# Named lists with independent row actions

This reproduces the boundary in [#430](https://github.com/pyro-swift/vein-ui/issues/430) using only the existing declarative list API. The short list realizes its entire range; the windowed list realizes two of 100 positions. Both use `View.open_list` and ordinary keyed `open_row` children, explicit list and row names, and an independent ordinary button in each row. Item 2 is disabled. No row is selectable or an option.

```sh
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" scripts/web-anchor-flow27.sh --named-row-lists "$pin" "$new_evidence_directory"
```

Blood 0.0.27, Mac arm64, Chromium. Exact supported UI digests:

| Profile lane | UI SHA-256 |
|---|---|
| Native field, through composed-action-reveal | `bf9d62dba7657bafa7a86997f8a75e9e5fd2f83340dc0966190056785e9e1fc2` |
| Web ordinary, through composed-action-reveal | `9abbae8aee53a710df984fa67963c5c52df7a60eeab940cdc7c2971e0ae1bd88` |
| Web registered font, through composed-action-reveal | `5381d0515a193a1de4df013c191b265d0d1f9e56870a895f8e0436496611c7dd` |

Both real Web binders use one linked Wasm, SHA-256
`8a714aef73af15b8392c006b48d0e9e8efe1dab38f403c529284f1ff8f8811d0`.
No engine or host changes are necessary for this observation.

## Existing coverage and boundary

The native logical Scene passes 1/1. The named List, ListItem and Button
roles, labels and parent IDs are already correct. Short item 1 retains
the same row and action IDs across position 1 of 2, 3 of 3 and 2 of 2.
Windowed item 15 retains its identity at position 6 of 100. The
disabled action is represented in the accepted semantic tree but has
no admitted control authority. The list and row themselves are
non-actions. Tab skips the disabled action; the actual retained row
activation routes once. A nonmodal cover removes admitted base actions,
and dismissal restores them. This is logical native coverage, not
operating-system accessibility validation.

Four actual Chromium journeys (ordinary and registered-font binders,
Canvas 2D and WebGPU) at 358 px all complete. Insertion, reorder,
removal, overlay and dismissal retain the correct admitted controls;
Tab order and real keyboard and pointer activations agree. The
disabled action remains disabled without selectable or pressed
semantics. Unmounted items leave the DOM. The initial accepted
packet has distinct stable parent IDs for all four ordinary buttons,
matching the native row IDs. It has no group or semantic-owner
records for the lists or rows.

Despite these positive controls, neither named list nor its row
semantics appears in Chromium AX at any observed phase: 0/32
list membership observations. No list/listitem DOM nodes exist;
each actual button has generic ancestry. The runner explicitly
reports missing membership instead of asserting a false green.

The smallest missing capability is accepted List/ListItem projection,
including names, stable row IDs, realized membership and truthful
position/count metadata for virtual windows. Bind only already
admitted row actions to their actual accepted row and list; do not
create synthetic options, selectable state, actionable list/row
controls, stale ownership, or extra Tab stops. Named Group projection
does not supply list semantics. An extension needs independent
validation and a declared compatible profile; this fixture does not
implement or claim one.

## Opt-in ordinary list projection

```sh
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" \
LEGACY_NAMED_ROW_LISTS_PROOF="$previous_proof" \
  scripts/web-anchor-flow27.sh --ordinary-lists "$pin" "$new_evidence_directory"
```

Use the original `--named-row-lists` gate's retained output for
`LEGACY_NAMED_ROW_LISTS_PROOF`. The optional cross-version Wasm check
does not rebuild that predecessor.

The ordinary-list Web successors of the typed-dialog profiles use the
existing owner plane and 64-byte records: kind 8 is a named passive
List; kind 9 is its named passive ListItem. The latter carries real
one-based set position and complete set size, not the number of visible
children. Each row has at least one current ordinary button in the
unchanged control plane. The row and list have no new hit, route or
focus authority. The host validates the actual direct parent IDs and
layer before projecting passive ARIA ownership. Legacy group,
select-only and dialog owner records retain their existing partitions
and semantics.

This scope is intentionally the admitted, direct row-action case.
Rows with mixed selectable/composite or cross-layer child controls do
not receive a partial ordinary-list claim. Empty, text-only,
unlabelled, non-passive or unsupported nested lists are not newly
projected; neither are positions/counts that cannot be represented
truthfully in the existing 32-bit words.

Qualified Blood 0.0.27 Web profile digests:

| Lane | UI SHA-256 |
|---|---|
| Ordinary | `eef173e875dffd562f861940758736378d2b80c942d303489a12be29cb3a3db8` |
| Registered font | `605346073e7805901c0f17653212afb005d8d46d440e93a71b356bca316c746e` |

The two binders share linked Wasm SHA-256
`cab46c089b1c74b741b8d6b5c29ccf52d0b2ab3b5c39899aba02957d2029bd51`.
Stock controls 49/49 and both ABI checks passed. Mac arm64 Chromium
passed five journeys: both binders on Canvas 2D and WebGPU with an
independent select-only choice in the same frame, plus one list-only
control. All 66 strict list membership observations passed (137
actual action-to-row-to-list AX ancestry observations). Reorder,
removal, re-insertion, disabled rows, cover/dismiss, exact DOM
position/count, real keyboard/pointer actions and selector
open/pick/focus restoration were asserted. Direct writer/reader
checks refused the mixed selectable row and retained both actual
ordinary actions in a multi-action row; 74 malformed owner plans
were rejected before DOM changes.

Both previous hosts refused the new typed records before first
publication. Both new hosts accepted the earlier Wasm without
inventing list ownership, and retained real Tab/Enter actions. The
earlier native logical proof remains applicable; the new profiles
change Web projection only. There is no native OS accessibility or
physical screen-reader qualification in this result.
