# Third-party notices

## Blood UI

Copyright (c) 2026 Anomaly. Distributed under the [MIT License](pkg/ui/native/BLOOD-LICENSE.txt).

The reference revision is [Blood v0.0.22, commit 0d07ddc](https://github.com/anomalyco/blood/tree/0d07ddcf89721ce27cff19f8a346029fc0f28937/pkg/ui). [The reference lock](tests/reference/package.lock) records the package hashes.

This distribution includes the Blood UI runtime under `pkg/ui/blood`, the app runner, the authority, doc, handoff, render_plan and tokens packages, common Windows host headers, the shared types in `mac/ui_types.h`, Wayland stubs, the unmodified Win32 shell, UI Automation and DirectWrite files, and the upstream native smoke test. The package manifests select this renderer and omit upstream test batches. The Blood package resolver requires a single source for the shared UI namespace.

`pkg/ui/native/ui_*.inc` adapts the CPU sections of the original Windows renderer. `ui11.hlsl` and its generated shader bytecode derive from the original Blood UI shader programs. The source and generated files keep the original license notice in the native directory.

Run `python tools/upstream.py` to compare the original files byte for byte using the pinned lock. The source archive includes the renderer and its tests. The Blood toolchain, Windows SDK, test dependencies and graphics drivers are installed separately.
