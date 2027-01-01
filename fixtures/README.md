# Fixtures

Fixtures are small independent consumers of the engine. They demonstrate the underlying APIs, not the Kit's widgets. Each versioned test is run by its matching gate, rather than through a second test runner.

| To investigate | Start here |
|---|---|
| Identity and ownership | [identity/](identity/), [identity gate](../scripts/identity.sh) |
| Layout and collections | [constraint-flow/](constraint-flow/), [responsive-grid/](responsive-grid/), [anchored-overlays/](anchored-overlays/), [keyed-collection/](keyed-collection/), [portable suite](../scripts/keyed-collection.sh) |
| Environment, semantics and resources | [environment/](environment/), [composite-semantics/](composite-semantics/), [resource-gauges/](resource-gauges/) |
| Projected canvas faces | [Independent consumer](blood26-canvas-faces/), [Metal and capacity gate](../scripts/mac-canvas-faces26.sh) |
| Draw-time and intrinsic text widths on Blood 0.0.27 | [Mac and measured Web wrap probe](text-wrap27/) |
| Optional draw-time Web measurement | [Draw cache and accepted frame probe](draw-measure27/) |
| Text during a Mac redraw on Blood 0.0.27 | [Runner and native text client](blood27-mac-field-route/), [E01 counterexample](../docs/mac-field-route27.md) |
| Mac named keys during a 1 Hz refresh on Blood 0.0.27 | [E01 control observer](blood27-mac-navigation/), [capture and replay](../evidence/blood27-mac-navigation/README.md) |
| Native window receipts and text on Blood 0.0.26 | [blood26-mac-receipts/](blood26-mac-receipts/README.md), [blood26-ordinary-text/](blood26-ordinary-text/README.md) |
| Immutable text and input on Blood 0.0.26 | [Independent consumer](blood26-line-stops/), [displayed stop limits](../docs/line-stops26.md) |
| Confirmed immutable line geometry trial | [Independent consumer](blood26-line-route/), [headless Metal scope](../docs/line-route26.md) |
| Restoring an unfocused Mac window on Blood 0.0.26 | [Independent consumer](blood26-mac-restore/), [wake and retirement evidence](../docs/mac-restore26.md) |
| Covered Metal windows on Blood 0.0.26 | [Runner and AppKit sibling](blood26-mac-cover/), [drop and retry measurements](../docs/mac-cover26.md) |
| Ordinary window visibility on Blood 0.0.26 | [Independent consumer](blood26-mac-visibility/), [AppKit comparison](../docs/mac-visibility26.md) |
| Virtual row accessibility on Blood 0.0.26 | [Independent consumer](blood26-mac-hierarchy/), [AppKit comparison](../docs/mac-hierarchy26.md) |
| Mac outline notifications on Blood 0.0.26 | [Runner and observer](blood26-mac-hierarchy/posts/), [posting boundary](../docs/mac-outline-posts26.md) |
| Mac navigation during repaint on Blood 0.0.26 | [Runner and Scene consumers](blood26-mac-navigation/), [counterexample](../docs/mac-navigation26.md) |
| Native keyboard delivery on Blood 0.0.26 | [Independent fixture](blood26-key-queue/queue_tests.blood), [queue ownership and measurements](../docs/key-queue26.md) |
| Native input and rendering reference | [tracer/](tracer/), [framework-exam/](framework-exam/), [render-replay/](render-replay/) (historical gates) |
| Current Web triangle host | [web-triangle26/](web-triangle26/) (0.0.26; isolated optional gate) |
| Spatial and Web reference | [spatial-paint/](spatial-paint/), [spatial-viewport/](spatial-viewport/), [spatial-pick/](spatial-pick/), [web-preview/](web-preview/), [web-tree/](web-tree/) (historical gates) |

For other fixtures, start with the matching named script in [scripts](../scripts/README.md). The scripts own toolchain and host selection.
