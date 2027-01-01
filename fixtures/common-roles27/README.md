# Shared 0.0.27 semantic declarations

The same multiple-list, select-only and field declarations can now be
used by the portable and native focus profiles. Choose an opt-in profile
instead of changing the stable pins or rebuilding a succession of old
profiles.

| Profile | Start from |
|---|---|
| `portable-focus-roles` | `portable-focus` |
| `mac-focus-roles` | `mac-focus` |
| `mac-image-focus-roles` | `mac-image-focus` |
| `mac-font-focus-roles` | `mac-font-focus` |
| `mac-outline-focus-roles` | `mac-focus-roles` |
| `mac-outline-field-focus-roles` | `mac-outline-focus-roles` |
| `mac-trace-focus-roles` | `mac-focus-roles` |
| `mac-active-trace-focus-roles` | `mac-trace-focus-roles` |
| `mac-outline-trace-focus-roles` | `mac-outline-focus-roles` |
| `win-d3d11-focus-roles` | `win-d3d11-focus` |

For a field application without the outline adapter, reuse
`mac-orphan-portal-focus-multiple-lists-inline-anchor-hug-select-only-fields`
from the existing qualification. The old stages and digests remain unchanged.
Build from fresh stock or an exact ancestor of the requested profile, not
from an unrelated sibling. Windows D3D11 starts from its separately
verified renderer stage.

The hierarchy patch inserts its outline marker beside the composite mark
reader. A context-only rebase of the existing hierarchy patch permits it
to follow the roles rather than precede them. The staging tool checks the
original patch digest, the transformed patch digest and the full input,
intermediate and final UI digests. No relaxed patch application is used.
Every new profile's full package digest matched an independent trial
applying existing host patches before the role patches.

For the explicit editable list capability, select the additive [common input profiles](../common-input27/README.md) instead. The existing profiles below keep their original declarations and digests.

## Reproduce

```sh
scripts/common-roles27.sh "$pin"
# Include Windows source on an already verified D3D11 workspace:
scripts/common-roles27.sh "$pin" "$win_d3d11_workspace"
```

The runner creates its own private absolute temporary directory and
removes it on exit, including after a failed test. Capture stdout if a
durable receipt is needed.

The VM test uses the same public CompositeSem literals on every profile,
including an unchanged caller with legacy fields and an unchanged legacy
signature. It checks new states, relation IDs and the new role. The native
compiled Scene test uses FakeShell and OutlineText; it admits the four
declaration types together through the ordinary View entry.

Observed on Mac arm64 using Blood 0.0.27:

- All ten new profiles staged to their independent exact postimages. All
  earlier profile definitions and patch hashes unchanged.
- The eleven VM declaration tests passed, including the existing Mac field
  profile and Windows D3D11 source evaluated by the Mac VM.
- Two native compiled Scene tests passed on the portable and Mac outline
  trace profile. Native AX, UIA, AT-SPI, physical display, Windows runtime
  and full renderer/profile behavior are not qualified by these tests.
- No Web profiles are changed here.
