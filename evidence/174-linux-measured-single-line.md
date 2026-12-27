#174: measured Linux single-line commit (scoped)

Source: 68323e3288f82a8cc38216729dc6395a5d23d083, tree f7eaa5a3906e0cd10ac014a7aac85a3f5dda0934. Base: 5ddd67188f3abc93dd46688112dcf34178c24beb.

Portable environment: 27/27 passed, including two new pending-permit tests. Linux adapter and native fixture passed type/ownership checks in a checksum-verified Linux staging workspace.

Native: WSL Ubuntu 24.04, software Vulkan (lavapipe), Headless strict receipt lane. Blood pin 0d07ddcf89721ce27cff19f8a346029fc0f28937; compiler SHA256 00ef5d447d5caaf6ee633e00cf645aeb4904c7fd9f0e381145721d99067bfc88; sysroot SHA256 60311d420d7c5e1d833e429e320a613d3bebb85a00a87cb1d710b74d419211af; wgpu v29 library SHA256 be0d8270dd9d78e1039eeb413ee21be8a89776a752e56d6b0f57eefbbc2d749c. All seven source patch stages passed before/after checksums.

Native targeted fixture: 1/1 passed, exit 0. At 18pt the host advance for `iiii` is positive and smaller than `WWWW`; both corresponding layout widths agree with the measured host advances within 0.1pt before presentation. An attempted CJK commit is rejected without changing revision. Strict offscreen submission is Submitted/Unknown, not Displayed. Both label regions contain more than eight bright raster pixels on the observed 2× backing. The initial native run passed all geometry and receipt assertions, then failed the fixture's incorrect 1× buffer assumption (800 != 400); the final fixture changed only coordinate mapping to the observed backing. The production adapter did not change between those runs.

SHA256 of exact staged files:

- engine/identity.blood: 53726f2e3f392b709644d5d39f3c52a9002110c4d05761da07927ab134048575
- host_linux/ime_clipboard.blood: d7a18f061f134ef495f411d01ec04c655ccc0d757232b610eeb0153bee797fd0
- fixtures/linux-host/host_tests.blood: 304ed3c6247a7628f8da93f26e0dc6e4eff101ef304f1772e63fa43c9c1addbe
- Initial failed native log: 81e371f4f7cda9eb75551a07e7413ab3a6895787c8068f11f366ff3f71af0549
- Final native log: 5a936ed1cb1c3225467947d2fd901078a0089449ce6264eddfd80c35dc3f0ec6
- Staging log: aea97d4e9620481d64bc997cf9bc831dae9be643ea24a1b840fe4861b008d23d

Scope: opt-in measured first declaration, bounded printable ASCII fixed-height Text and Button; legacy default unchanged. The native API does not attest face provenance or glyph coverage; this witness is the known Latin specimen and system face only. No claim of arbitrary font/CJK, custom registry, Field/IME, paragraph/inline, interactive relayout, other backends, physical display, or complete product typography parity.

## Single-line wrap admission correction

Reviewed source 100f54f5f41099f52681e98287e7820d38d38c48 (tree 988b917c4a973348db9fb4f543b8870e8a6196f2). Pinned native renderer selects wrapping above `RUN_WRAP_HEIGHT_RATIO` (2.2× point size). Both Text and Button now require a fixed height at most that limit using a conservative 1/16pt floor, reject a larger minimum height, and reject explicit leaf flow overrides. No blanket renderer or legacy layout change.

Portable red: 1/2 passed before correction, tall narrow Text incorrectly admitted. Green: 2/2 passed, including valid typed fixed-height labels, tall narrow Text/Button, Hug Button, wrapping Text, CJK, field and foreign/stale permits. Native fixture typecheck passed. WSL rerun on the unchanged verified toolchain and exact staged correction: 1/1 passed, exit 0. Both tall narrow Text and Button refused before commit without touching revision, the prior logical rect or pending receipt; existing valid native width and actual raster ink assertions still passed. Previous evidence above remains the historical run.

Final staged SHA256:
- engine/identity.blood: 2f089f31730a82d8dd1ef7349c98dc66cd8abfda1c2c2ae1ffb8b836019a1248
- host_linux/ime_clipboard.blood: d7a18f061f134ef495f411d01ec04c655ccc0d757232b610eeb0153bee797fd0
- fixtures/linux-host/host_tests.blood: 0e2b2cc1a2ec2a6bce5ce16c7908a02c4298f9c6ef0933b1a54273d81a64d75f
- Native corrected rerun log: 5a936ed1cb1c3225467947d2fd901078a0089449ce6264eddfd80c35dc3f0ec6 (same 1/1 receipt text).

Scope remains fixed-height ASCII Text/Button first commit, not arbitrary interactive relayout or paragraph support.
