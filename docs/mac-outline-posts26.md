# Mac outline notifications on Blood 0.0.26

[Vein #273](https://github.com/pyro-swift/vein-ui/issues/273) tests the boundary between a queryable AppKit object and the adapter's call to post its change. The [active projection](mac-active26.md) already changes the focused object while one Blood group owns the keyboard.

## Which change belongs to which object?

- Apple’s [custom control guide][guide] treats queries, actions and accessibility notifications separately. An [outline][outline] inherits the table contract. Apple requires notification when [selected rows][selected] change. The macOS 26.5 SDK’s `AppKit.framework/Headers/NSAccessibilityProtocols.h:138–171` gives the table itself as the target.
- The same SDK’s `HIServices.framework/Headers/AXNotificationConstants.h:59–66,230–251,293–295` identifies the new focus object, the table or outline's row count, the affected disclosure row and the selected set. The expansion comment repeats “collapsed”, but the expanded and collapsed constants and abstracts are distinct. Use the surviving row and check its new disclosed state.
- Sort direction is a property of this [marked button](../patches/blood-v0.0.26-mac-hierarchy.patch), separate from its label and value. Apple’s [notification list][notifications] has no dedicated sort-direction change. The experiment uses one [layout change][layout] on the host view, with the changed header or outline in [UI elements][hints]. This is a local choice. No forced announcement or invented button value is involved.

## What the host posted

[Blood’s adapter][blood] posts layout, title, value and focus changes. Adding the [active profile](mac-active26.md) made the desired row queryable. [Selection moved from B to C](../evidence/blood26-mac-outline-posts/active.log#L5-L11) while focus stayed on B, without a post. The same gap affected a sort-only update and both disclosure changes. Keep the [correction](../patches/blood-v0.0.26-mac-outline-posts.patch) optional for marked outlines.

| Adapter calls after warmup | [Stock](../evidence/blood26-mac-outline-posts/stock.log) | [Active](../evidence/blood26-mac-outline-posts/active.log) | [With correction](../evidence/blood26-mac-outline-posts/posts.log) |
|---|---:|---:|---:|
| Focus on the new object | 2 | 8 | 8 |
| Selection on AXOutline | 0 | 0 | 7 |
| Count on AXOutline | 0 | 0 | 2 |
| Collapse / expand on AXRow | 0 / 0 | 0 / 0 | 1 / 1 |
| Layout on the host view | 8 | 8 | 10 |
| Total calls / distinct targets | 10 / 3 | 16 / 7 | 29 / 9 |

The [consumer](../fixtures/blood26-mac-hierarchy/posts/main.blood) has one group binding and 100,000 virtual rows. B and C both read “Same”. The observer counts each retained row object separately and identifies the view, group, outline and button by their unique positions in this fixture. One settled synthetic Down moved focus from B to C without another selection post. Sort reversed, then C and B swapped positions. The same C remained focused and selected. These changes each produced one layout post. The host view reports AXUnknown. Inspect the changed element in its user info. Clearing the sort mark also identified the header.

A fresh AppKit press reached key 3 once. Eviction cleared the projected selection and returned focus to the group. Reinsertion of key 3 produced D. C refused a press before and after reinsertion. Collapse and expansion each changed the visible selection, count and disclosure. The seven selection posts track changes to **visible selected objects**, including removal and reappearance as the realized slice changes. They do not count user commands.

The fourth row G was wholly outside the three-row viewport. Active included G in its visible and selected arrays. The optional stage keeps G in the emitted rows but excludes it from both arrays. Selecting and expanding G alone, redrawing the same state and changing selection on an ordinary unmarked list produced no posts. The [checker](../fixtures/blood26-mac-hierarchy/posts/check.py) requires the full set of targets and counts at every step and rejects any post to an absent or fully clipped row.

## Voice cursor across a slice change

The fixture sends `EV_A11Y_ACTION` with `A11Y_ACT_VOICE` through the owned window's public `post_event` inbox. Blood decodes it as `.Voice` for selected row E at index 41. The sort button keeps keyboard focus. The slice moves from indices 40–42 to 50–52 with the same 100,000 rows. Stock and [active](../evidence/blood26-mac-outline-posts/active.log#L74-L82) retain E at its old index with in-viewport bounds. In the original posts stage the outline still reported E as selected after the shift, then posted both I and E when the fixture selected I.

The optional stage now retires a marked leaf or branch when it would otherwise survive solely as an offscreen voice cursor. The outline [posts one cleared selection, then one selection of I](../evidence/blood26-mac-outline-posts/posts.log#L85-L97). E is disabled and refuses both presses. Ordinary lists keep Blood’s voice retention behavior. The gate runs the upstream accessibility tests on the corrected stage.

## Observation limits

The [gate](../scripts/mac-outline-posts26.sh) prepends [two forwarding functions](../fixtures/blood26-mac-hierarchy/posts/trace.h) only to each disposable adapter compilation. Immediately before each real call, the [observer](../fixtures/blood26-mac-hierarchy/posts/observer.m) queries the owned view and records target identity, role and public state. It starts after initial mount. Separate builds omit this instrumentation and repeat all queries and actions. Stock exposes an ordinary AXList with row selection flags and group focus. It supplies logical revisions. Staged runs require a new [accepted Metal receipt](../patches/blood-v0.0.26-mac-accepted-frame.patch#L5-L12) before the transition and a matching settled route. The [negative controls](../fixtures/blood26-mac-hierarchy/posts/test_check.py) insert a second receipt after the first post or read and change the route to match it. Both traces must fail. [Publication](../patches/blood-v0.0.26-mac-receipts.patch#L103-L121) and Blood input handling stay unchanged.

**PARTIAL for assistive technology.** These are adapter submissions. The replay cannot see AppKit-generated traffic, [client delivery](https://developer.apple.com/documentation/applicationservices/1462089-axobserveraddnotification) or speech. The stock Mac adapter supplies no voice cursor event in this replay. VoiceOver was off. No AX client, system hook or permission prompt was used. Spoken verification remains with [Kit #221](https://github.com/pyro-swift/vein-ui-kit/issues/221). The visibility check covers the direct outline viewport and host view. Clipping by enclosing semantic scrollers, arbitrary window occlusion, physical input, timing under load and other platforms remain unqualified.

## Replay

Use the [verified pin](toolchains.md) on an interactive arm64 Mac. Run the windows serially.

```sh
scripts/run-mac-onscreen-gates.sh "$pin" --outline-posts
scripts/run-mac-onscreen-gates.sh "$pin" --active
scripts/run-mac-onscreen-gates.sh "$pin" --hierarchy
shasum -a 256 -c evidence/blood26-mac-outline-posts/inputs.sha256
python3 fixtures/blood26-mac-hierarchy/posts/check.py evidence/blood26-mac-outline-posts
python3 -B fixtures/blood26-mac-hierarchy/posts/test_check.py
```

See the [recorded versions and controls](../evidence/blood26-mac-outline-posts/measurements.txt). To opt in on a fresh disposable archive, follow the [active stage sequence](mac-active26.md) then run `scripts/stage-blood26-mac-outline-posts.sh "$workspace"`. It checks the active packer and hierarchy adapter digests, patches `pkg/ui/a11y.blood` and `pkg/ui/mac/a11y_mac.m` and requires no new declaration. Before applying a node update, the adapter visits the emitted objects and snapshots each marked outline’s realized rows, selected set and count. It compares after links and focus are current. Temporary storage scales with realized rows, independently of the model count.

**Rollback and retirement.** Omit that last stage and rebuild to recover the active column. Keep both earlier profiles as controls. On an upstream change, use the equivalent upstream declarations and run the corrected expectations on the unpatched adapter. Remove this stage once those checks and both existing controls pass, including target identity, no duplicate posts and retirement. Review any changed baseline before updating expectations.

[blood]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/a11y_mac.m#L770-L794
[guide]: https://developer.apple.com/library/archive/documentation/Accessibility/Conceptual/AccessibilityMacOSX/ImplementingAccessibilityforCustomControls.html
[outline]: https://developer.apple.com/documentation/appkit/nsaccessibilityoutline?language=objc
[selected]: https://developer.apple.com/documentation/appkit/nsaccessibilitytable/accessibilityselectedrows%28%29?language=objc
[notifications]: https://developer.apple.com/documentation/appkit/nsaccessibility-swift.struct/notification?language=objc
[layout]: https://developer.apple.com/documentation/appkit/nsaccessibility-swift.struct/notification/layoutchanged
[hints]: https://developer.apple.com/documentation/appkit/nsaccessibility-swift.struct/notificationuserinfokey/uielements?language=objc
