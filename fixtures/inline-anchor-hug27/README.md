# Inline anchored Hug height (Blood .27, #375)

The optional `mac-orphan-portal-focus-multiple-lists-inline-anchor-hug`
profile extends the existing
`mac-orphan-portal-focus-multiple-lists` parent. For a non-gate anchored
child with a declared earlier anchor, fixed width and Hug height inside
a fixed-width/fixed-height Stack, the height-down pass uses its already
measured natural height, not the short trigger Stack's height. The
ordinary explicit constraints still apply. Existing anchor projection
checks the anchor, chooses/clamps its available side, remeasures when
capped, and supplies the same displayed hit and semantic geometry.
There is no new layout or protocol.

This does not remove overlay contributions from general Hug/Row/Column
sizing (#315, #337), change text shaping (#310), apply to every overlay
or infer dimensions from a previous frame. Existing profile definitions
and hashes are unchanged. Roll back by selecting the parent and
rebuilding.

## Replay

Use the [verified 0.0.27 release/source](../../docs/blood27.md), arm64
macOS with Metal, and Pillow for PNG coverage checks. Allocate a private
staging directory and place evidence logs outside it:

```sh
scratch=$(mktemp -d "${TMPDIR:-/tmp}/inline-anchor375.XXXXXX")
TMPDIR="$scratch" scripts/inline-anchor-hug27.sh "$pin27" >inline-anchor375.log 2>&1
```

Run foreground with the usual disk-reserve/timeout guard. Once the
command and all descendants exit, preserve the logs, PNGs or other
needed evidence from the printed directory. Remove only the private
staging directory allocated for this replay; do not sweep shared roots
or clean live builds.

The independent consumer compares the same declarations on both exact
profiles. It also checks the existing root sibling and identity-only
sibling: both can obtain their content height, but a Column sibling
moves the following control. The parent test explicitly records the
inline failure.

## Observed result

Blood source `635fdfc3b31d20361847ba01d5da6d3fd8193937`, released
0.0.27 compiler, Vein `466288a`, macOS arm64 26.5.2 offscreen Metal 1×.

| Observation | Parent | Candidate |
|---|---:|---:|
| Fixed trigger height | 24 | 24 |
| Inline Hug panel width | 240 | 240 |
| Inline Hug panel height | 24 | 93.46875 |
| Measured body height | 49.464844 | 49.464844 |
| Following control y | 28 | 28 |
| Action admitted/focused on open | no | yes |

Support controls: explicit height 120 stays 120; unanchored overlay Hug
in the short Stack stays 24; near the lower edge, both profiles flip the
anchored panel above the trigger. Root and identity-only siblings both
measure 56 pt, but the ordinary Column sibling moves following content
60 pt. Their behavior did not change.

On the candidate, narrowing the window and the placed panel to 160 pt
changes measured body height to 65.953125 and panel height to 109.953125.
The button remains contained. Restoring width recovers the same
rectangles and focus. The obsolete pick is rejected. A shorter viewport
caps the panel at 77 pt. Logical button semantic height is 15.535156 pt;
the actual offscreen PNG shows 16 action-fill rows instead of 24,
within one backing-pixel rounding. A clipped press delivers no action;
pressing the visible portion delivers one. Both Escape and the existing
outside dismissal request restore trigger focus without moving the
following control.

Parent 3/3, candidate 3/3, 11 existing retained anchor tests and
2 native orphan-focus tests passed (13/13); pristine prerequisites
49/49, invariants 7/7. The precise tested trial UI digest was
`713aed3c4d6afa39590594c2877f66efcb25611c766811c7fc8ac31e19df5d4d`.
The canonical new leaf was subsequently staged from pristine source and
matched that exact digest; no repeated build was needed. All 75
pre-existing profile definitions and patch hashes compare identically.

No browser leaf, physical display, OS keyboard/IME or screen-reader
certification is included.

## Shared native declaration profiles

The same fixed-owner inline Hug patch is available after the common input
declarations, without changes to existing profiles or patch bytes. Append
`-inline-hug` to the following leaves:

| Existing input profile | New opt-in starts from |
| --- | --- |
| portable, mac, mac-image, mac-font, win-d3d11 | Their respective `*-focus-roles-input` |
| mac-outline, mac-trace | `mac-focus-roles-input-inline-hug` |
| mac-active-trace | `mac-trace-focus-roles-input-inline-hug` |
| mac-outline-field, mac-outline-trace | `mac-outline-focus-roles-input-inline-hug` |

The Mac trace and outline host suffixes are unchanged. The ordinary
`mac-field-focus-roles-input` and current Web profiles already include the
patch, so they need no new variant. This changes only the fixed-owner anchored
Hug height behavior, not general out-of-flow allocation, orphan-focus policy,
or host receipt/accessibility mechanisms. Restore the preceding profiles for
rollback.

Run the shared staging and declaration checks, with the existing offscreen
pixel and hit fixture on Mac:

```sh
scripts/common-roles27.sh "$pin" --inline-hug
scripts/common-roles27.sh "$pin" --inline-hug "$win_d3d11_workspace"
```

The second command requires an already verified `win-d3d11` workspace.
It evaluates Windows source on the local compiler, not a Windows renderer.

Observed on arm64 Mac using Blood 0.0.27:

- All ten new complete UI digests match independent postimages obtained by
  applying the existing inline patch to each original input leaf. The checked
  staging chain also matches these digests, including incremental outline and
  trace descendants and the verified D3D11 starting workspace.
- Ten VM declaration replays and one portable native logical Scene replay
  pass. This is source and logical behavior, not Windows rendering.
- The unchanged inline fixture passes 3/3 on the historical outline-field
  control (explicitly expecting its 24 pt clamp), 3/3 on the new outline-field
  profile, and 3/3 on the existing ordinary field profile. Both positive
  profiles measure the same natural 93.46875 pt height, 109.953125 pt at
  160 pt width, and an action clipped to 15.535156 logical pt in a 77 pt
  panel. Both pixel checks see 24 full and 16 clipped fill rows. Explicit
  height, edge flip, focus return, stale pick rejection and the original
  sibling flow controls pass. No physical display, OS input or accessibility
  certification is implied.
