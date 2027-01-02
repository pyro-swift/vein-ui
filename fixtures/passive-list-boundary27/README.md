# Ordinary passive list boundary (#479)

Use the existing direct View declarations only. A Text leaf declared as a
direct child of `View.open_list` already has the logical ListItem role
and its original text as its name. A row container with one decorative
Text child and an explicit row label supplies the name once. A separate
unnamed row with an ordinary Text child has an empty row name and a real
Label child. The unnamed list does not require an invented name.

```sh
scripts/passive-list-boundary27.sh "$pin27"
```

The probe executes the existing Web Surface writer natively using the
bounded inline, registered-font profile
`web-font-radio-group-wrapped-runs-passive-leaves-horizontal-reveal-heading-level`.
That exact profile includes the existing [ordinary lists](../named-row-lists27/README.md)
and [passive leaves](../web-passive-leaves27/README.md) extensions. It
does not stage or change any production patch. The two short reading
lists realize their complete range and change 2→3→2 through insertion,
reorder and removal. A separate named list has one ordinary row action
as a positive control. Two unrelated buttons and an ordinary passive
label remain independent.

## Observed

Blood 0.0.27, native arm64 execution: 49 pristine checks and the focused
Surface writer witness 1/1 passed. The [logical and packet
observations](results.txt) confirm stable identities, actual parent
relations, truthful positions/counts and exactly one logical content
owner in the tested direct, explicitly named or nested-text cases.
The two lists without actions have **zero** list, row or label records
in the Web semantic transport. The accepted control plane has exactly
three real buttons, the group-owner plane exactly the positive action
list and row, and the passive-leaf plane exactly the independent label.
The writer still emits ordinary paint runs (9/11/9 across the phases).
The test does not inspect painted glyphs. It directly rejects a passive
row Focus and Press request and verifies actual action delivery to the
ordinary buttons.

## First loss

* A named list and explicitly named text-only row already satisfy
  `SemTree.ordinary_list_row`. The writer's
  `collect_ordinary_list_owners` walks the existing real control plane,
  so the passive pair is never emitted. A naturally named direct Text
  row or unnamed list fails the helper's explicit naming predicate
  even earlier.
* A direct Text row is already a ListItem rather than a passive Label.
  The nested ordinary Label is marked as a passive leaf in the logical
  tree, but `passive_leaf_ancestry` rejects its ListItem/List ancestors.
* The existing host `prepareOrdinaryLists` also requires names and
  nonempty owner children linked to actual row controls. Neither
  renderer can supply the missing semantic owner relationship from
  paint. The focused test stops at the rejected transport boundary;
  it does not rerun the original #430 browser qualification or claim
  fresh mounted DOM, browser AX, physical display or screen-reader
  evidence for these passive lists.

The smallest next capability is an accepted semantic-preorder
projection of passive lists and their actual rows, not an imitation
button or selectable option. Preserve the existing action-bearing
record contract and use an explicitly admitted extension for the new
structural case. Allow an unnamed list to remain unnamed. A direct
text row owns its original name; a structural unnamed row owns its
actual text child. Resolve identity, visibility, semantic parent and
reading order from the same accepted tree, including the relation to
neighboring actions and leaves. Reconcile the passive hierarchy without
creating a hit or Tab target. Qualify a complete new writer/reader
pair and retain the previous #430 compatibility checks before adoption.
Visible list markers, nested interactive rows, virtualization and
platform accessibility are outside this first counterexample.
