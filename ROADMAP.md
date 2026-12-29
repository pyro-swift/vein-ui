# Vein UI engine roadmap

Aortask → Vein UI Kit → Vein UI

Aortask owns product data and decisions. Kit provides the public Blood UI framework and components. Vein UI implements the engine. Only Kit's private UI adapter talks to the engine on behalf of the product. The build can lock transitive engine inputs. Product UI source and Kit's exported signatures must stay free of engine types.

This is the migration target. The first proof is a live Activity table that survives search, sort, keyboard selection, refresh and resize. Native input, performance and release checks still require their own evidence.

## Upstream-first qualification

The [retained overlap audit](docs/retained-overlap-audit.md) ([#238](https://github.com/pyro-swift/vein-ui/issues/238), completed) establishes the reuse boundary: prefer Blood's Scene, input authority, layout, text, motion, inspection and resource lifecycle. Keep only the additional contracts that real consumers need.

- Finish native scale and text correctness under [#76](https://github.com/pyro-swift/vein-ui/issues/76) and [#174](https://github.com/pyro-swift/vein-ui/issues/174). Qualify Linux fractional scale separately under [#77](https://github.com/pyro-swift/vein-ui/issues/77). Live Web backing-scale repaint [#240](https://github.com/pyro-swift/vein-ui/issues/240) is complete; broader Web qualification [#22](https://github.com/pyro-swift/vein-ui/issues/22) remains open.
- Kit owns its existing recipe/theme and visual lint ([Kit #165](https://github.com/pyro-swift/vein-ui-kit/issues/165)). Reuse Blood's SVG raster and native image lifecycle for the bounded icon pilot ([Kit #104](https://github.com/pyro-swift/vein-ui-kit/issues/104), then [#166](https://github.com/pyro-swift/vein-ui-kit/issues/166)). Add only a proven missing generic engine seam; keep unqualified Web image presentation separate.
- Keep the official Blood pin and digest-checked patches reproducible. Requalify the next official release under [#201](https://github.com/pyro-swift/vein-ui/issues/201), retire overlays only after pristine regressions pass ([#204](https://github.com/pyro-swift/vein-ui/issues/204), [#236](https://github.com/pyro-swift/vein-ui/issues/236)). Development source changes to text/icon size encoding require explicit ABI requalification.

## Accepted decision · Activity rendering on macOS

Keep full Metal redraws for changed frames in the CPU-ranked Activity view (A). Skip redundant submissions only when the visual result, backing, semantics and input authority are all unchanged. Preserve sampling cadence and require a fresh accepted frame whenever authority is uncertain.

The [Metal replay](evidence/metal-activity/README.md) changed a median 55.5 of 64 cells per update. A had the lowest median GPU time (166 µs). Defer indirect command caching (B) and clipped texture replay (C). Reconsider separate static and dynamic layers (D) only for a stable layout with measured end-to-end gains. This decision covers the replay workload. Packaged application performance remains unverified.

Prioritize avoiding redundant frames and reducing CPU work in layout, text measurement and data updates. [#211](evidence/mac-cpu-noop/README.md) demonstrated suppression for passive content on the isolated macOS CPU stage only. [#212](evidence/mac-cpu-damage/README.md) ruled out copying the full bitmap for clipped CPU redraws in that experiment.

Before evaluating [#145](https://github.com/pyro-swift/vein-ui/issues/145), resolve [#140](https://github.com/pyro-swift/vein-ui/issues/140) and [#144](https://github.com/pyro-swift/vein-ui/issues/144). Compare the existing commit path with an opt-in latest-value binding on the same fixed-size labels and 60-sample, 1 Hz chart. Keep normal commits for sorting, identity or geometry changes. Adoption requires material CPU savings, equivalent visual and semantic results, and unchanged resource and frame-authority guarantees.

## P0 · Ordinary desktop behavior

| Start now | Evidence needed |
| --- | --- |
| [vein-ui #192](https://github.com/pyro-swift/vein-ui/issues/192) within [vein-ui #124](https://github.com/pyro-swift/vein-ui/issues/124) | An owned Windows window edits text and activates once on a fresh CPU frame. Reject stale input even after geometry returns to its original size. |
| [vein-ui #187](https://github.com/pyro-swift/vein-ui/issues/187) | Reflow during drag, including the 300 and 280 logical pixel cases. Retire stale routes together with #192. Keep the old bitmap visual only. |
| [vein-ui #141](https://github.com/pyro-swift/vein-ui/issues/141) | Compare active, idle, hidden and restored macOS windows at equal cadence and backing size. Preserve selection and focus. |

Keep the existing GPU path available to [vein-ui-kit #41](https://github.com/pyro-swift/vein-ui-kit/issues/41). Before Kit qualifies interactive Windows CPU support, verify #192 and #187 on the same engine revision. This check covers input and resize only. Full CPU qualification remains under #124. No application needs a CPU-specific loop. Treat missing text ([vein-ui #161](https://github.com/pyro-swift/vein-ui/issues/161)), scale ([vein-ui #76](https://github.com/pyro-swift/vein-ui/issues/76)) and input fencing ([vein-ui #126](https://github.com/pyro-swift/vein-ui/issues/126)) as correctness work wherever reproduced.

## Parallel work and release

- **P1 for the first application.** [vein-ui #144](https://github.com/pyro-swift/vein-ui/issues/144) proves generic virtual rows, focus, scroll and bounded realization. [vein-ui-kit #28](https://github.com/pyro-swift/vein-ui-kit/issues/28) owns the Table. [vein-ui #145](https://github.com/pyro-swift/vein-ui/issues/145) needs measured benefit before changing paint updates.
- **Text and interaction.** [vein-ui #172](https://github.com/pyro-swift/vein-ui/issues/172), [vein-ui #174](https://github.com/pyro-swift/vein-ui/issues/174) and [vein-ui #177](https://github.com/pyro-swift/vein-ui/issues/177) track remaining text and interaction coverage.
- **Platform qualification.** [vein-ui #140](https://github.com/pyro-swift/vein-ui/issues/140) supplies attribution. Windows [vein-ui #142](https://github.com/pyro-swift/vein-ui/issues/142) still depends on it and [vein-ui #122](https://github.com/pyro-swift/vein-ui/issues/122) and [vein-ui #126](https://github.com/pyro-swift/vein-ui/issues/126). Linux [vein-ui #143](https://github.com/pyro-swift/vein-ui/issues/143) needs [vein-ui #125](https://github.com/pyro-swift/vein-ui/issues/125) and the ledger. These dependencies do not block Mac experiments or the Kit API.
- **Desktop RC.** [vein-ui #20](https://github.com/pyro-swift/vein-ui/issues/20) precedes [vein-ui #21](https://github.com/pyro-swift/vein-ui/issues/21). Preserve the 10k workload, lifecycle, soak, accessibility and physical host gates. [aortask #191](https://github.com/pyro-swift/aortask/issues/191) evaluates the packaged application separately. Defer optional host expansion and video until the desktop gates allow them.

Report a missing primitive with a minimal independent consumer. Keep application entry points, themes, widgets and process concepts out of the engine.
