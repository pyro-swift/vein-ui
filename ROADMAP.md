# Vein UI engine roadmap

The [desktop MVP](https://github.com/pyro-swift/vein-ui/issues/1) is a retained engine for independent Blood consumers. The first question for each request is whether the pinned Blood implementation already does the job. Follow the [reuse audit](docs/retained-overlap-audit.md). Keep one layout tree, one input authority and one host lifecycle.

**Ownership.** Applications choose data and behavior. [Vein UI Kit](https://github.com/pyro-swift/vein-ui-kit) owns widgets, themes and the application API. For applications using Kit, keep engine types inside its internal adapter, out of public signatures and product source. Consumers supply intent, state and constraints. Blood and Vein resolve available space, measure text, size and place content, clip, route input, render and publish accepted frames. Never require consumers to inspect layout storage, measure glyphs, guess from the viewport or last frame, branch on a backend or rewrite the host.

## Next: prove the existing paths

[Research #299](https://github.com/pyro-swift/vein-ui/issues/299) gates implementation of all three independent checks in [spec #300](https://github.com/pyro-swift/vein-ui/issues/300). The spec commits to behavior, not a new API.

| Check | Starting evidence | What still needs proof |
| --- | --- | --- |
| [#301 Local reflow](https://github.com/pyro-swift/vein-ui/issues/301) | A [staged direct View](https://github.com/pyro-swift/vein-ui/issues/299#issuecomment-8271080677) wrapped four equal cells in a 300 pt column inside a 1000 pt viewport without a window. | Compare [grid and flow](docs/responsive-grid.md) with unequal labels, wrappers and widths assigned during layout. Resize both ways. Reserved height must match actual rows, with stable focus, selection and one activation. |
| [#302 Intrinsic panels](https://github.com/pyro-swift/vein-ui/issues/302) | The [root portal](docs/anchored-overlays.md) handles placement and clipping. A fixed-height control cannot prove natural height. | Wrap multilingual text at the final width, independent of trigger height. Check edge flips, clipping, picking and accessibility on the same frame, then dismissal and focus return. Keep [paragraph layout](https://github.com/pyro-swift/vein-ui/issues/175) separate. |
| [#303 Web startup](https://github.com/pyro-swift/vein-ui/issues/303) | [Browser checks](evidence/blood27/web.txt) cover rendering and fonts. A resolved startup call alone does not prove presentation. | Run the unmodified ordinary and optional-font hosts in a real browser. Check initial state, zero-size deferral, font failure, rejected frames, one accepted update and clean restart. |

For each check, replay a minimal independent consumer on stock Blood, then the matching Vein stage. Record revisions, profile, supported entry point and expected versus observed behavior. Keep retained nodes and direct View results separate. A screenshot cannot prove input or state delivery.

**Decision:** reuse a supported path, correct consumer usage, report upstream or extend Vein. Require a failing example, passing control and rollback before a generic extension. If no supported path exists, name the owner and keep the dependent behavior blocked until a qualified revision passes. A documented reuse result is complete.

## Pins and platform limits

[Blood 0.0.26](docs/toolchains.md) remains the portable pin. The last frozen native integrator pin is 0.0.25. Keep each consumer on its qualified host profile. [0.0.27 staging](docs/blood27.md) is opt-in. Its [qualification record](evidence/blood27/README.md) covers only its recorded revision, not later [profile changes](patches/blood-v0.0.27-profiles.json). Retire patches only after stock passes the paired regression ([#201](https://github.com/pyro-swift/vein-ui/issues/201), [#204](https://github.com/pyro-swift/vein-ui/issues/204), [#236](https://github.com/pyro-swift/vein-ui/issues/236)).

| Lane | Evidence and remaining gates |
| --- | --- |
| macOS | [Ordered field profiles](https://github.com/pyro-swift/vein-ui/pull/293) are opt-in. Qualification for [live edits](https://github.com/pyro-swift/vein-ui/issues/287) and [Tab and Space](https://github.com/pyro-swift/vein-ui/issues/291) remains open. [Focus fill](https://github.com/pyro-swift/vein-ui/pull/295), [sRGB blending](https://github.com/pyro-swift/vein-ui/pull/296) and [streamed shadows](https://github.com/pyro-swift/vein-ui/pull/298) are separate capabilities. Metal offscreen pixels do not establish cross-host parity or physical display behavior. |
| Windows | The 0.0.27 qualification record covers object builds, not presentation. Keep D3D12 as stock. Pair [CPU input](https://github.com/pyro-swift/vein-ui/issues/192) and [live resize](https://github.com/pyro-swift/vein-ui/issues/187) on one revision, including 300 and 280 pt. Retire stale routes even after size restoration. [CPU rendering](https://github.com/pyro-swift/vein-ui/issues/124) stays optional. |
| Linux | Xvfb and software Vulkan do not qualify physical Vulkan, [Wayland presentation](https://github.com/pyro-swift/vein-ui/issues/125), [fractional scale](https://github.com/pyro-swift/vein-ui/issues/77), IME or screen readers. |
| Web | [Backing-scale repaint](https://github.com/pyro-swift/vein-ui/issues/240) passed its own gate. Headless Canvas 2D and WebGPU composition do not qualify [the whole host](https://github.com/pyro-swift/vein-ui/issues/22), mobile devices or long sessions. |

## Desktop release gates

- Keep [native scale](https://github.com/pyro-swift/vein-ui/issues/76), [prepared text](https://github.com/pyro-swift/vein-ui/issues/161), [typography](https://github.com/pyro-swift/vein-ui/issues/172), [measured geometry](https://github.com/pyro-swift/vein-ui/issues/174) and [focus and hover](https://github.com/pyro-swift/vein-ui/issues/177) on the correctness track. Export evidence before releasing [private build directories](https://github.com/pyro-swift/vein-ui/issues/294).
- Use the [resource ledger](https://github.com/pyro-swift/vein-ui/issues/140) to compare active, idle, hidden and restored windows. [Mac](https://github.com/pyro-swift/vein-ui/issues/141) can proceed independently. [Windows](https://github.com/pyro-swift/vein-ui/issues/142) needs [presentation](https://github.com/pyro-swift/vein-ui/issues/122) and [input fencing](https://github.com/pyro-swift/vein-ui/issues/126). [Linux](https://github.com/pyro-swift/vein-ui/issues/143) needs [compositor confirmation](https://github.com/pyro-swift/vein-ui/issues/125).
- Run the [10k workload](https://github.com/pyro-swift/vein-ui/issues/20) on physical desktop hosts, including 100 window cycles and a two-hour soak, before the [engine RC](https://github.com/pyro-swift/vein-ui/issues/21). Verify accessibility, packaging and rollback separately. Use the [verification index](scripts/README.md) for the matching pin. Product acceptance, optional hosts and video are outside this gate.

## Accepted decision: Activity rendering on macOS

Keep full Metal redraws for changed frames in the CPU-ranked Activity view (A). Skip redundant submissions only when the visual result, backing, semantics and input authority are all unchanged. Preserve sampling cadence and require a fresh accepted frame whenever authority is uncertain.

The [Metal replay](evidence/metal-activity/README.md) changed a median 55.5 of 64 cells per update. A had the lowest median GPU time (166 µs). Defer indirect command caching (B) and clipped texture replay (C). Reconsider separate static and dynamic layers (D) only for a stable layout with measured end-to-end gains. This decision covers the replay workload. Packaged application performance remains unverified.

Prioritize avoiding redundant frames and reducing CPU work in layout, text measurement and data updates. [#211](evidence/mac-cpu-noop/README.md) demonstrated suppression for passive content on the isolated macOS CPU stage only. [#212](evidence/mac-cpu-damage/README.md) ruled out copying the full bitmap for clipped CPU redraws in that experiment.

Before evaluating [#145](https://github.com/pyro-swift/vein-ui/issues/145), resolve [resource attribution #140](https://github.com/pyro-swift/vein-ui/issues/140) and [virtual row focus and scrolling #144](https://github.com/pyro-swift/vein-ui/issues/144). Compare the existing commit path with an opt-in latest-value binding on the same fixed-size labels and 60-sample, 1 Hz chart. Keep normal commits for sorting, identity or geometry changes. Adoption requires material CPU savings, equivalent visual and semantic results, and unchanged resource and frame-authority guarantees.
