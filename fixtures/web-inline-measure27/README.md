# Inline anchored panels and draw measurement on ordinary Web

The opt-in profile
`web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus-tab-exit-select-only-inline-anchor-hug-draw-measure`
extends the [select-only Web leaf](../choice-owners27/README.md) with the
existing [inline anchored Hug](../inline-anchor-hug27/README.md) and
[draw measurement](../draw-measure27/README.md) patches, plus
`quiescent-inline-anchor-cap`. Roll back to the exact select-only parent.

The previous cap retry was restricted to `MotionPref.Instant`; a normal
browser surface opens Full or Reduced. A capped inline panel thus clipped
its wide-layout children instead of arranging them for the available width.
The new patch reuses the existing single cap retry on quiescent layout
frames when a declared fixed-width Hug panel belongs to a fixed Stack
and its projected scale is one in both axes. Paint-only frames and
scaled panels keep the previous clipping path: projected sizes are not
logical constraints. It preserves active-track, handoff and Instant
behavior. Non-Instant morphs, ghosts, active scrolling and moving view
springs remain projection-only. The retry precedes final paint, control
projection and routing. No new host API, ABI or imports.

The measured preview opts into `Surface.step_measured_with` and the
existing BrowserTextHost/BrowserTextProbe pair. The same staged package
still builds through ordinary `step_with` with zero imports and outline
layout. This is the system-font Web branch, not the registered-font
branch. No font parity, animated panel, editable field or native Metal
qualification is implied.

## Replay

Use a private temporary directory, the [0.0.27 pin](../../docs/blood27.md),
Chrome and Playwright. Preserve needed receipts, then remove only your
own temporary root after its child processes exit.

```sh
scripts/web-blood27.sh "$pin27" --inline-measure
RECEIPT_DIR="$out" node fixtures/web-inline-measure27/browser.cjs "$out"
```

The builder verifies exact profiles, two/two/zero imports and identical
parent/candidate host assets. The native Scene probe counts actual
layout passes, checks unchanged sibling geometry and preference, and
retains the projection-only path for active tracks, root anchors and
non-unit projected scale.
The browser compares the parent, measured candidate and import-free
candidate with Full and Reduced motion on Canvas 2D and WebGPU.

## Recorded result

Mac arm64, Chrome 159.0.8154.113, Blood 0.0.27.
The measured candidate's draw and Hug button widths both matched the
browser canvas reference of 81.7700 logical units. The parent's draw
fallback was 86.4; the import-free candidate remained 86.4/80.

| Inline action | Earlier incomplete combination | Candidate |
|---|---:|---:|
| Wide, 420 logical units | y112, 224×24 | y112, 224×24 |
| Narrow, 160 | y112, 152×24 clipped | y128, 144×24 |
| Restore, 420 | not qualified | y112, 224×24 |
| Vertical cap, surface 124 | not qualified | y112, 224×12 |

The earlier rejected combination had only the two existing patches on
the Tab-exit leaf (UI digest
`f470b176198bf888e4143d8a41d11d0692a93cc41dbadb21d0769100de4f129d`).
Retained Wasm negative controls reproduced the narrow crop on both
backends and motion preferences. The parent and negative controls ran
unchanged; the final hardened measured and import-free builds passed
all 10 affected browser cases (18 distinct cases including both
controls, 14 through the default command). All 24 final captured green
action pixel bounds matched the accepted geometry. The visible part of the
vertically capped action admitted one pointer activation; the clipped
part admitted none. Tab, Shift+Tab and Escape closed the panel and
restored the expected focus. Each draw-only string reached the measured
browser once; injected measurement failure did not publish changed
state.

Native Full/Reduced/Instant required two layouts on narrow resize and
one on restoration. Active tracks and unrelated root anchors retained
one. On the initial quiescent trial, a scaled action expected at 179.2
was incorrectly reduced to 140.8 with two layouts; a residual vertical cap
also caused an extra focus-paint layout. The hardened patch preserves
179.2 with one layout and zero layouts on unchanged focus paint/idle
with the same clipped bounds. Those two tests failed before hardening
and passed afterward. Native 5/5, pristine 49/49, renderer unit and
invariants 7/7 passed. All 80 previous profiles and patch hashes remain
unchanged.

| Wasm | SHA-256 |
|---|---|
| Measured parent | `8969aaad858e05665a9e144be2efe6861bc4fe64f5a55f5d2a420e2b0a85cf25` |
| Measured candidate | `f90de4adfb68bb55e9f9afb2e83f50ee14ccc8dbf8f841ffa6524630b60bbd63` |
| Import-free candidate | `1adea5376d8b6dbc3eb1e41176e34ecf0487cb58a694b82bc59f29a382ea2169` |
