# Documentation

Follow [ADR-0006](adr/0006-prefer-upstream-releases.md). Daily work, CI and releases use Stable Blood 0.0.26 for the portable engine and each qualified native pin. [Blood v0.0.30](../evidence/blood30/README.md) is Candidate only.

[Development waves and acceptance](development-waves.md)

The engine is a portable retained UI contract over Blood. Applications own their widgets and themes. See [independent verification](independent-verification.md).

## Repository map

| Path | Purpose |
|---|---|
| [engine/](../engine/) | Portable package: identity, layout, input, rendering contracts, resources and collections |
| [host_mac/](../host_mac/), [host_win/](../host_win/), [host_linux/](../host_linux/) | Native window, input, accessibility and presentation adapters |
| [fixtures/](../fixtures/README.md) | Small independent consumers and regression tests |
| [scripts/](../scripts/README.md) | Local tests and pinned build/staging helpers |
| [patches/](../patches/README.md) | Version-bound changes to Blood's UI package |
| [evidence/](../evidence/README.md) | Recorded qualification results and reproducible evidence |
| [assets/](../assets/) | Reference assets used by fixtures |

## Engine contracts

- [Retained wrapper audit](retained-overlap-audit.md): native Blood composition boundary and proven retirement candidate.

- [Identity and ownership](identity-contract.md), [native tracer](native-tracer-contract.md), [nested declarations](nested-declarations.md), [composite semantics](composite-semantics.md)
- [Constraint flow](constraint-flow.md), [responsive grid](responsive-grid.md), [anchored overlays](anchored-overlays.md), [keyed collections](keyed-collections.md), [environment](environment.md)
- [Geometry and input](geometry-input-contract.md), [keyboard queue ownership](key-queue26.md), [focus and modal](focus-modal.md), [text and IME](text-ime.md), [pacing and motion](pacing-motion.md)
- [Resource lifetime](resource-lifetime.md), [resource gauges](resource-gauges.md), [framework exam and budgets](framework-exam-budgets.md)

## Rendering and assets

- [Immutable line stops](line-stops26.md) and the [offscreen route trial](line-route26.md)
- [Projected faces in an ordinary Blood canvas](canvas-faces26.md)
- [Ordinary view paint and image lifetime](ordinary-view-paint26.md)
- [Transparent texels in ordinary Metal images](image-alpha26.md)
- [Rendering capabilities](rendering-capability-spec.md), [render replay](render-replay.md), [render parity](render-parity.md)
- [Spatial paint](spatial-paint.md), [viewport](spatial-viewport.md), [picking](spatial-pick.md), [Web spatial](web-spatial.md)
- [Static assets](static-assets-contract.md), [async assets](async-assets-contract.md), [GIF](gif-assets-contract.md), [APNG](apng-assets-contract.md), [WebP](webp-assets-contract.md), [SVG motion](svg-motion-contract.md), [native asset qualification](native-assets-qualification.md)

## Platform integration

- [Blood 0.0.27 opt-in staging, patch inventory and verification](blood27.md)
- [Mac text delivery during redraw on Blood 0.0.27](mac-field-route27.md)
- [Ordinary window visibility on Blood 0.0.26](mac-visibility26.md) and [waking a restored standard window](mac-restore26.md)
- [Fully covered Metal windows on Blood 0.0.26](mac-cover26.md)
- [Virtual row accessibility on Blood 0.0.26](mac-hierarchy26.md)
- [Mac outline notifications on Blood 0.0.26](mac-outline-posts26.md)
- macOS: [receipts](mac-receipts.md), [accepted-frame trace](accepted-frame-observation-research.md), [image retirement](mac-image-retirement26.md), [accessibility](mac-a11y.md), [text quality](mac-text-quality.md), [inspector](mac-inspector.md)
- Windows: [host](win-host.md), [rendering](win-rendering.md), [IME/UIA](win-ime-uia.md), [signal retirement](windows-signal-retirement-design.md)
- Linux: [host](linux-host.md), [rendering](linux-rendering.md), [IME/AT-SPI](linux-ime-atspi.md), [Wayland owner](linux-wayland-content-owner.md), [DPI buffer](linux-dpi-buffer-plan.md)
- Web: [Blood 0.0.26 triangles](web-triangles26.md), [preview](web-preview-tracer.md), [tree](web-tree-host.md), [assets](web-asset-host.md), [managed budget](web-managed-budget.md)

## Roadmap and qualification

[Roadmap](../ROADMAP.md), [current toolchains](toolchains.md), [desktop release readiness](desktop-release-readiness.md), [compatibility matrix](compatibility-matrix.md), [historical pin and rollback](release-pin-rollback.md). The last two record older toolchain results, not current-platform qualification. See the [current verification map](../scripts/README.md) before choosing a gate.

Research decisions for [owned desktop overlays](desktop-overlay-research.md)
and [clipboard and drag transfer](desktop-transfer-research.md) describe
the capability limits and test order after desktop qualification.
