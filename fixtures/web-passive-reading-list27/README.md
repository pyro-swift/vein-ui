# Passive reading lists (#481)

The new opt-in successor of the cumulative heading-level Web profile
preserves fully realized ordinary lists without creating controls. It
uses the same `View.open_list` declarations and accepted semantic tree
as the [writer boundary witness](../passive-list-boundary27/README.md).
That witness and the [action-bearing list gate](../named-row-lists27/README.md)
remain unchanged.

Only ordinary, unnamed structural ancestry and a completely realized,
visible list with one direct passive text item or one simple row/column
per logical position is admitted. A direct Text item owns its natural
name; a named structural item must contain only one explicitly
decorative Text child. An unnamed item can have one actual passive
Label child, not an invented name. The List name can be absent.
The writer refuses a partial hierarchy, malformed positions, unexpected
children or mixed action/selection owners. A fully hidden or partially
rejected list disappears; restoration is determined from the current
accepted tree. Nested lists, virtual windows, scroll/clipping subsets,
multiple content children, markers and modal/overlay variants remain
separate.

## Passive reading list V1

The existing optional passive-leaf plane uses explicit closed tags
11 (List), 12 (ListItem), and 13 (owned Label). Tags 1–4 are reserved
for progress/separator and 5–10 are existing authored heading levels.
All records carry original IDs, actual parent, exact name, positive
visible bounds and the ordinary control-relative ordinal; only the item
has its existing truthful set position and size. Neither the native ABI,
control plane nor group-owner projection for action-bearing rows changes.

The writer follows accepted preorder. A single monotone declaration
cursor locates list roots and each direct row is inspected once, using
the existing semantic identity index for membership. A list record
group is discarded in full if any member or capacity check fails.
The reader permits the new tags only in the passive-leaf plane and
validates the complete contiguous preorder, actual roles, parent IDs,
same ordinal, positions/count, non-action ownership, and mutually
exclusive item-name or owned-text paths. Previous readers explicitly
reject the new tags. Existing unlevelled and levelled headings, ordinary
labels/images and action-bearing lists retain their original meanings.

The existing passive mirror reconciles actual nested List/ListItem nodes
in the accepted reading order; the optional list name is a list label,
while row names are actual text content rather than a duplicate label.
An unnamed row's actual Label child is kept under that row. Neither
structure is a button, an option, a Tab stop or another painter. The
existing #430 owner path stays independent.

## Replay

```sh
scripts/web-blood27.sh "$pin27" --passive-reading-list
```

The two reading lists use the same neutral witness as #479, and the
actual row action is a positive control. An explicitly authored level-4
heading and ordinary passive labels interleave the lists. Insertion,
reorder, deletion, whole-list hide and partial row hide/rejection,
restoration and actual button Tab/activation are checked in both
Canvas 2D and WebGPU. Inspect independent source assertions, raw
transport, actual nested DOM, Chromium AX descendants and composed
ink. Corruptions exercise unknown tags, foreign roles/planes, orphan
parent, wrong count, duplicated row content and incomplete transfer:
no rejected new snapshot may advance accepted state or paint.

Use an existing previous-reader site for the compatibility rejection:

```sh
node fixtures/web-passive-reading-list27/browser.cjs "$new_site" "$previous_site" --old-only
```

This does not qualify platform screen readers or native list markers.

## Matched compatibility

The cumulative UI tree hash is
`207a51e5ff7705de328198b495e178fbdfcd9061e87a4204cd17bacb044723c1`.
On Blood 0.0.27 and Chromium 159, both backends passed six snapshots
and seven rejected transfers each. The hidden phase had zero green ink
but retained one magenta row (145 pixels); restoration recovered the
previous 368 green and 277 magenta pixels on each backend. Reading
positions, keyed IDs, single exposed text per row and the original action
owners were checked independently.

The exact preceding heading-level site's reader rejected the new
transport before paint on both backends. For the reverse direction,
verify the preceding site's complete manifest, copy it, and replace
only `abi.js`, `window.js` and `host.js` from the new site. Run the
original `fixtures/web-heading-level27/browser.cjs` against that copy.
The existing authored levels, implicit browser level 2 and all ten
invalid transfers passed this replay.

Likewise, verify the existing pair of ABI 2 field sites from the
horizontal-reveal gate and copy both. Replace only the same three files
in `current-fixed`, verify the original Wasm and released editor bytes
are unchanged, and run the unmodified
`fixtures/field-horizontal-reveal27/browser.cjs COPIED_PAIR --passive-leaves`.
The retained editor failure/pass contrast was `[false,true,false,true]`.
This qualifies host compatibility with the previously built sites, not
a newly compiled field or native platform implementation.
