# Vein UI engine roadmap

Aortask → Vein UI Kit → Vein UI

Aortask owns product data and decisions. Kit provides the public Blood UI framework and components. Vein UI implements the engine. Only Kit's private UI adapter talks to the engine on behalf of the product. The build can lock transitive engine inputs. Product UI source and Kit's exported signatures must stay free of engine types.

This is the migration target. The first proof is a live Activity table that survives search, sort, keyboard selection, refresh and resize. Native input, performance and release checks still require their own evidence.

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
