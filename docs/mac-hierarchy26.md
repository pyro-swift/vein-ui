# Virtual rows in AppKit on Blood 0.0.26

[Engine #252](https://github.com/pyro-swift/vein-ui/issues/252) uses a [standalone consumer](../fixtures/blood26-mac-hierarchy/main.blood) with one ordinary `ui.app.Runner` window. A native [observer](../fixtures/blood26-mac-hierarchy/observer.m) queries the owned Metal view through AppKit. The two child labels are both “Same”. The assertions use element identity, native attributes, action results and reducer counts.

| AppKit query at the initial focus | Stock and Mac receipt stage | Optional hierarchy stage |
|---|---|---|
| List role, row role and subrole | AXList, AXRow, AXTableRow | AXOutline, AXRow, AXOutlineRow |
| Total rows, realized children, current index | 100000, 3, 42 | 100000, 3, 42 |
| Child disclosure level | Default 0 | 1, with parent at 0 |
| Parent expanded / disclosed | Yes / no | Yes / yes |
| Name button sort | Unknown | AXSortButton subrole, ascending |
| Row selected / list selected rows | Yes / unavailable | Yes / one realized row |
| View focused element | Actual focused row | Actual focused row |

## Replay and use

From this repository on arm64 macOS with the [verified pin](toolchains.md), run the foreground test serially.

```sh
scripts/run-mac-onscreen-gates.sh "$pin" --hierarchy
shasum -a 256 -c evidence/blood26-mac-hierarchy/inputs.sha256
```

To opt in on a fresh disposable Blood archive, use the stages below in order. The gate also repeats the same consumer with the diagnostic `--accepted-frame-trace` option on the second stage and requires a new accepted Metal drawable before every reported AX transition. Other combinations of native patches are unqualified.

```sh
scripts/stage-blood26-portable.sh "$workspace"
scripts/stage-blood26-mac-host.sh "$workspace"
scripts/stage-blood26-mac-hierarchy.sh "$workspace"
```

Call [`View.describe_outline`](../fixtures/blood26-mac-hierarchy/outline.blood) on an existing list (`.List`), a direct list item (`.Row { level, branch }`, zero-based u8 level), or a sorted button (`.SortButton { ascending }`). Omit the marker for an unsorted button. These marks participate in Blood's semantic diff and use the reserved 16-bit field in its unchanged 64-byte node layout. Continue supplying the ordinary flags or composite state for selection and expansion, `ListAt` for the total and slice, `Cmds.focus` for focus, and `on_click` for the single action. No labels encode the extra attributes.

After a reorder the same focused object moves to index 41 while selection stays at 42. A press queued before the replacement frame produces zero reducer calls. A fresh press reaches key 3 once. Removing key 3 disables its retained element. Inserting the same key gives it a new object, selection and focus. The old object refuses presses even after reinsertion. A fresh press on the settled replacement reaches key 3 once. Collapse retires both children and focuses the parent. Clearing the marks restores the ordinary roles, unknown sort and a working push button.

**Timing boundary.** A newly mounted focus target may schedule a follow-up paint. An immediate test press during that transition was dropped by the receipt gate. The replay checks the new object's focus first, then observes a sort-only change on a later accepted frame before sending the fresh press. It never retries an input. See the [measurements](../evidence/blood26-mac-hierarchy/measurements.txt).

**Limits.** PARTIAL for assistive technology. VoiceOver was disabled. Speech, remote AX clients, physical input, screen reader notifications, scrolling to an unrealized item and retention of an offscreen VoiceOver cursor were not exercised. Only realized marked rows are enumerated in this fixture. AppKit focus here comes from actual row focus. A separate active descendant while focus stays on a parent requires the [optional active projection](mac-active26.md). Explicit disclosure parent links and sort column relationships are unsupported. Windows, Linux and Web have no qualification from this test. On those hosts or without this stage, omit the markers and keep ordinary Blood semantics.

**Retirement.** The same observer runs first against [stock](../fixtures/blood26-mac-hierarchy/stock.blood) and the [receipt stage alone](../fixtures/blood26-mac-hierarchy/staged.blood). Only the observed flat result exits 5. A changed baseline fails the gate for review. On an upstream upgrade, use the upstream equivalents in the control adapter and require exit 0 across all seven states without the hierarchy patch. Then remove this stage and its manifests. To roll back now, rebuild the archive without the final stage and use the ordinary adapter.
