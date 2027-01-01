# Toolchains and platform evidence

Follow [ADR-0006](adr/0006-prefer-upstream-releases.md). Daily work, CI and releases use Stable Blood 0.0.26 for the portable engine and each qualified native pin. [Blood v0.0.30](../evidence/blood30/README.md) is Candidate only.

Run `scripts/check-blood30-stock.sh "$pin"` for the isolated Candidate layout check.
The [frozen dev experiment](../evidence/blood-head/pin.txt) used commit 2843736. Its version string does not identify the official release.
The versioned entries below preserve earlier validation and rollback procedures.

The [0.0.27 historical profile](blood27.md) has a separate verified staging path. Consult the [scope, known failures and Kit handoff](../evidence/blood27/README.md) before adopting a profile.

## Current portable pin

Blood 0.0.26, source commit `5e39bf1df33b6f948a10ad29dc8060682bf0233d`. The quickstart below stages this verified source and official release archive. Run [identity](../scripts/identity.sh) or the [portable suite](../scripts/keyed-collection.sh) on macOS arm64 or Linux x86-64.

Native stages on 0.0.26 are optional qualification profiles, not selected renderer defaults:

- macOS Metal: after the portable stage, run [stage-blood26-mac-host.sh](../scripts/stage-blood26-mac-host.sh). For an owned diagnostic window with actual accepted-frame receipts, see [Mac receipt fixtures](../fixtures/blood26-mac-receipts/README.md).
- Windows D3D11: before the portable stage, run `scripts/stage-win-d3d11.py <workspace> <renderer> --blood-version 0.0.26`. See the [same-hardware comparator](../evidence/win-d3d11-blood26/summary.md). D3D11 presentation qualification is separate.

Blood 0.0.26 includes the upstream Metal direct glyph/icon uploads. Follow [#201](https://github.com/pyro-swift/vein-ui/issues/201) for native migration and [#204](https://github.com/pyro-swift/vein-ui/issues/204) for patch retirement.

## Quickstart

On macOS arm64 or Linux x86-64 (Git, GitHub CLI and Clang; Linux requires Clang 20):

```sh
case "$(uname -s)/$(uname -m)" in
  Darwin/arm64) platform=macos-arm64 ;;
  Linux/x86_64) platform=linux-x86_64 ;;
  *) echo "Unsupported host"; exit 1 ;;
esac

pin="$(mktemp -d)"
gh release download v0.0.26 -R anomalyco/blood -D "$pin" \
  -p "blood-0.0.26-$platform.tar.gz" -p SHA256SUMS.txt
git clone --depth 1 --branch v0.0.26 \
  https://github.com/anomalyco/blood.git "$pin/source"

./scripts/identity.sh "$pin"
```

## Historical qualification

Blood 0.0.25 remains the last frozen native integrator pin. Reproduce the matching native gates from its exact checkout:

```sh
git worktree add --detach ../vein-ui-blood25 0f43d329afb1f1926980a9597df361292f3ff79c
```

The following results belong to the frozen Blood 0.0.22 revision and are not current native results:

| Target | Qualified scope at 0.0.22 | Remaining gaps at that pin |
|---|---|---|
| macOS arm64 | AppKit + Metal, Apple Silicon | VoiceOver TCC, 2h soak |
| Windows x64 | Win32/DComp + D3D12 + WARP, RX 6900 XT and NVDA | 2h soak |
| Linux x64 | wgpu-native + Wayland/X11/Headless, llvmpipe with fcitx5/ibus/orca | physical Vulkan GPU, 2h soak |
| Web wasm32 | Canvas 2D / WebGPU, routing, collections, assets and spatial planes | see compatibility matrix |

Reproduce the 0.0.22 gates from their frozen checkout and matching archive:

```sh
git worktree add --detach ../vein-ui-blood22 d9ca396dce89a8abe72f283d24856e9f27085314
cd ../vein-ui-blood22
```

Run `scripts/framework-exam.sh <pin>`, `scripts/render-replay.sh <pin>`, `scripts/spatial-paint.sh <pin>`, `scripts/spatial-viewport.sh <pin>` or `scripts/spatial-pick.sh <pin>` for the historical logical and asset gates.

- macOS: run `scripts/run-mac-onscreen-gates.sh <pin>` serially.
- Windows: run `scripts/win-host.ps1`, `scripts/win-ime-uia.ps1`, `scripts/win-gate.ps1`, `scripts/win-rendering.ps1` and `scripts/framework-exam-win.ps1` with `-Pin <pin>`.
- Linux: run `scripts/linux-host.sh`, `scripts/linux-ime-atspi.sh`, `scripts/linux-gate.sh`, `scripts/linux-rendering.sh` and `scripts/framework-exam-linux.sh` with `<pin>`.
- Web: run `scripts/web-preview.sh <pin> --vein-tree-full`.

The [compatibility matrix](compatibility-matrix.md) and [historical release and rollback guide](release-pin-rollback.md) provide exact measurements, limits and archive hashes.
