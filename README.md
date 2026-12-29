# Vein UI

[Engine roadmap](ROADMAP.md) · [Application framework and components](https://github.com/pyro-swift/vein-ui-kit)

A thin retained UI engine contract over Blood's `pkg/ui`. The portable core in `engine/` stays host-agnostic and exposes typed keyed identity, layout, routing, overlays, collections, asset adapters, and spatial canvas primitives to platform hosts.

## Platform status

These platform results belong to the frozen Blood 0.0.22 revision. For the current Blood migration, see [#201](https://github.com/pyro-swift/vein-ui/issues/201). The [compatibility matrix](docs/compatibility-matrix.md) records the original measurements and limits.

| Target | Host & renderer | Status |
| --- | --- | --- |
| macOS (`arm64`) | AppKit + Metal (`host_mac/`) | Qualified on Apple Silicon; VoiceOver TCC and 2h soak remain open |
| Windows (`x64`) | Win32/DComp + D3D12 + WARP (`host_win/`) | Qualified on RX 6900 XT + WARP + NVDA; 2h soak remains open |
| Linux (`x64`) | `wgpu-native` + Wayland/X11/Headless (`host_linux/`) | Qualified on Mesa `llvmpipe` + `fcitx5`/`ibus`/`orca`; physical Vulkan GPU and 2h soak remain open |
| Web (`wasm32`) | Browser host + Canvas 2D / WebGPU (`web/`) | Qualified across routing, collections, assets, and spatial planes |

## Toolchain pin

The portable engine targets Blood `v0.0.26` (source `5e39bf1df33b6f948a10ad29dc8060682bf0233d`). Use the release archive, its published checksums, and a matching source checkout:

```text
<pin>/blood-0.0.26-<platform>.tar.gz
<pin>/SHA256SUMS.txt
<pin>/source/
```

Run `scripts/identity.sh <pin>` or `scripts/keyed-collection.sh <pin>` on Linux x86-64 or macOS arm64. Both stage the portable package and verify exact source preimages. Native Mac and Windows qualification is separate; this portable update does not qualify a new desktop renderer or enable CPU diagnostics.

Optional native qualification profiles:

- Mac Metal: run `scripts/stage-blood26-mac-host.sh <workspace>` after the portable stage. See [receipt fixtures](fixtures/blood26-mac-receipts/).
- Windows D3D11: run `scripts/stage-win-d3d11.py <workspace> <renderer> --blood-version 0.0.26` before the portable stage. See the [same-hardware comparator](evidence/win-d3d11-blood26/summary.md).

Neither optional profile silently selects a renderer or claims native product qualification.

The last native integrator pin remains Blood 0.0.25. Run those matching scripts and fixtures from the frozen checkout:

```sh
git worktree add --detach ../vein-ui-blood25 0f43d329afb1f1926980a9597df361292f3ff79c
```

Blood 0.0.26 includes upstream Metal direct glyph/icon uploads, verified separately; the 0.0.25 overlays stay with their historical checkout. Track native adoption and temporary patch retirement in [#201](https://github.com/pyro-swift/vein-ui/issues/201) and [#204](https://github.com/pyro-swift/vein-ui/issues/204). To reproduce the older logical, asset and host gates, use their matching checkout and Blood 0.0.22:

```sh
git worktree add --detach ../vein-ui-blood22 d9ca396dce89a8abe72f283d24856e9f27085314
cd ../vein-ui-blood22
```

## Running gates

Static invariants (no Blood pin needed, also enforced by CI):

```sh
./scripts/check-invariants.sh
```

Historical logical and asset gates (frozen revision):

```sh
scripts/framework-exam.sh <pin>
scripts/render-replay.sh <pin>
scripts/spatial-paint.sh <pin>
scripts/spatial-viewport.sh <pin>
scripts/spatial-pick.sh <pin>
```

Historical platform host gates (run in the 0.0.22 checkout above):

- macOS: run onscreen AppKit/WindowServer timing gates serially with `scripts/run-mac-onscreen-gates.sh <pin>`, or run individual tracers such as `scripts/tracer.sh <pin>`.
- Windows: run `scripts/win-host.ps1`, `scripts/win-ime-uia.ps1`, `scripts/win-gate.ps1`, `scripts/win-rendering.ps1`, and `scripts/framework-exam-win.ps1` with `-Pin <pin>`.
- Linux: run `scripts/linux-host.sh <pin>`, `scripts/linux-ime-atspi.sh <pin>`, `scripts/linux-gate.sh <pin>`, `scripts/linux-rendering.sh <pin>`, and `scripts/framework-exam-linux.sh <pin>`.
- Web: run `scripts/web-preview.sh <pin> --vein-tree-full`.

## Documentation

Start with the [repository map](docs/README.md) to find source packages, fixtures, scripts and evidence.

- Core contracts: [native tracer](docs/native-tracer-contract.md), [identity & ownership](docs/identity-contract.md), [nested declarations](docs/nested-declarations.md), [geometry & input](docs/geometry-input-contract.md), [focus & modal](docs/focus-modal.md), [text & IME](docs/text-ime.md)
- Layout & collections: [constraint flow](docs/constraint-flow.md), [responsive grid](docs/responsive-grid.md), [anchored overlays](docs/anchored-overlays.md), [keyed collections](docs/keyed-collections.md), [environment](docs/environment.md), [framework exam budgets](docs/framework-exam-budgets.md)
- Rendering & spatial canvas: [render replay](docs/render-replay.md), [render parity](docs/render-parity.md), [static assets](docs/static-assets-contract.md), [spatial paint](docs/spatial-paint.md), [spatial viewport](docs/spatial-viewport.md), [spatial picking](docs/spatial-pick.md), [web spatial](docs/web-spatial.md)
- Platform hosts & release: [macOS receipts](docs/mac-receipts.md), [Windows host](docs/win-host.md), [Linux host](docs/linux-host.md), [Web host](docs/web-tree-host.md), [compatibility matrix](docs/compatibility-matrix.md), [pin & rollback](docs/release-pin-rollback.md)
