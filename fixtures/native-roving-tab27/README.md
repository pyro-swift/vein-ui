# Shared native roving Tab declaration and routing

The [ordinary](../roving-tab27/README.md) and [Radio](../radio-group27/README.md)
Web qualifications introduced one explicit `View.describe_roving_tab(entry)`
declaration. This fixture exercises the same public declaration and real
Scene routing on native profiles without a Web host adapter, platform
conditional, or alternate widget implementation.

The original `portable-polite-notice-declaration` profile refused the
consumer at check time, exit 2: no method `.describe_roving_tab` on
`ui.View<Msg>`. Zero tests executed. Merely accepting the method with no
native navigation behavior would not be compatible with the Web
declaration's contract.

## Profiles

Use the following opt-in native successors (their existing
`*-field-direction-grant` predecessors also retain the earlier polite
notice declaration):

| Native family | Successor |
|---|---|
| Portable | `portable-roving-tab` |
| macOS | `mac-roving-tab` |
| macOS field | `mac-field-roving-tab` |
| macOS outline | `mac-outline-roving-tab` |
| macOS outline field | `mac-outline-field-roving-tab` |
| macOS image | `mac-image-roving-tab` |
| macOS font | `mac-font-roving-tab` |
| macOS trace | `mac-trace-roving-tab` |
| macOS active trace | `mac-active-trace-roving-tab` |
| macOS outline trace | `mac-outline-trace-roving-tab` |
| Windows D3D11 diagnostic | `win-d3d11-roving-tab` |

Each has the same declared and shared Scene navigation implementation.
The existing raw-target Tab list is normalized to the existing typed
Tab entry representation without admitting any new target. The macOS
field lane already has that representation and retains its existing
hidden press and reveal behavior. The shared native patch is a locked
source rebase of the existing Web roving patch, omitting Web-only files
and adapting declaration and native routing context. The Radio routing
extension is the exact locked per-file fragment of the existing Web
Radio patch. There is one declaration, group-validation and traversal
algorithm, not a native widget copy.

The source parity check compared every native successor against the
canonical Web Radio profile's exact declaration, group validation and
Tab decision bodies. All 11 matched byte-for-byte. Each successor changed
only `pkg/ui/view.blood`, `pkg/ui/routing/routes.blood`, and
`pkg/ui/step.blood` relative to its exact predecessor. Native platform
bridges, Web JavaScript, ABI definitions and existing profiles remain
unchanged.

## Reproduce

```sh
scripts/native-roving-tab27.sh "$pin27" "$pinned_d3d11_renderer" "$new_evidence"
```

The runner reclaims its private working stage on exit and writes compact
receipts to the new evidence directory. It checks the controlled missing
declaration on the old profile, stages all 11 successors from their
locked predecessors, and runs the same actual direct consumer on the
three distinct native routing source families.

Actual native direct Scene: portable, macOS field and macOS outline field
each 1/1 passed, each using both the ordinary and homogeneous Radio
declarations. The consumer proved one entry/exit in both Tab directions,
real explicitly focused non-entry members, return to the preferred
entry, six explicit focus-owned Left/Right/Home/End/Up/Down commands,
separate activation, disabled-entry fallback and explicit focus rejection,
and unchanged sequential ordinary controls after removing the declaration.
The vertical bindings are simply caller policy in the fixture; the
engine does not assign vertical or horizontal defaults to any control.
Radio selection and activation stay separate from focus transfer.

On the actual macOS field successor, four existing hidden ordinary
action tests also passed: partial-to-wholly-clipped traversal, initial
and wrapping entry safety, nested scroll-ancestor reveal, and impossible
or disabled target refusal. No hidden press or pointer admission was
added to the other profile families. The pristine tests passed 49/49
and the existing seven release invariants passed.

The group bounds and unsupported structures are those of the existing
[roving](../roving-tab27/README.md) and [Radio](../radio-group27/README.md)
declarations. This is shared Scene logic and source qualification on the
named profiles. It does not qualify native accessibility roles, physical
assistive technology, all native platform renderers, or Windows runtime.
