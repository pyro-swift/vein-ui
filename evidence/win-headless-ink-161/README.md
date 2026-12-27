# #161 — Windows native headless text ink

Scoped native WARP/DirectWrite qualification on exact Vein main
`54dd7da23ea2b1b4f54a73d698e1bc702332aba8`, tree
`b9b3f9505c590f8825e9ea8e52e82444db69fd82`. Upstream Blood
`0d07ddcf89721ce27cff19f8a346029fc0f28937`, pkg/ui tree
`7111e3714d6d4dee768ee731dde412490493e1c9`. Windows x64 pin archive
SHA256 `52292dd17861f8f33edab7b8f395e52487184c5da01c6e2392d2cb2132cfbff`, extracted compiler
`c2126a3dcee206c40d7cc2f692b40ea5d200628b51aa944fc9017a485e36823c`,
sysroot `c7fcd24820b1153a14baca8e3bcf02f985ccaac5381e4766b3aa3bb67ef456dd`.

The supplied diagnostic is a scratch-only entry point using the same existing
WinSession headless DirectWrite APIs. Archive exact Blood packages
`pkg/ui pkg/abi pkg/verify`, apply the same ten SHA-verified patches as
`scripts/win-ime-uia.ps1` (flow, anchors, planned-grid, composite,
environment, wheel-residual, win-host, win-present-witness, win-uia-ime,
win-input-authority), and copy the exact Vein `engine` and `host_win`
directories into a disposable workspace. Do not run that script's native
window/NVDA gates. Add the diagnostic directory to a workspace including
`pkg/ui`, `pkg/ui/authority`, `pkg/ui/doc`, `pkg/ui/handoff`,
`pkg/ui/render_plan`, `pkg/ui/tokens`, `pkg/abi`, `pkg/verify`,
`engine`, and `host_win`.

Compile from an x64 VS 2022 Developer Command Prompt with pinned Blood
and the std-store, LLVM on PATH, isolated compiler caches:
`blood --db <scratch-db> build vein_161_headless.main -o <scratch-exe>`.
Provide `BLOOD_UI_FORCE_WARP=1`, `VEIN_LATIN_PNG=<scratch>/latin.png`, and
`VEIN_CJK_PNG=<scratch>/cjk.png`. Run the owned executable hidden with a
30-second timeout.

One actual headless native run exited 0, elapsed 148 ms, with no stderr.
A blank static text node and each changed label used the same 240×120
viewport and fixed 200×32 label geometry. RGB readback was 115200 bytes.
Latin text changed 274 pixels and CJK text 303; every changed pixel was
brighter and inside the label rectangle. Actual headless snapshot flush
succeeded before each screenshot; no presented authority was acquired.
The two PNGs were visually checked to contain the expected Latin and
CJK glyphs, with no desktop or user data.

Evidence and distinction of scopes:
- Actual native static label ink and prepared snapshot readback: PASS.
- Portable CJK field-preedit splice and invalid native identity predicate:
  previously qualified in PR #166, not re-executed natively here.
- Exact binary SHA256
  `4758ab584404012fbc9d689a667f985a8d22c439d4f51a35e254205167305386`
  (1,278,976 bytes), unchanged after run.
- Initial scratch diagnostic failed compilation due to moving a borrowed
  label; changed only the scratch test to clone its label. Initial source
  SHA `8432cabb1adfe861c2f902054bff732a8b99e2ad7033759d819c62a664a423f1`;
  first failure log SHA
  `0abb2e8ee90c91d2d582fe7a63ecee77aa9c5881216e3d995d8ce92d360f2908`.
  Successful local build log SHA
  `009d4bb637ad01a7584e80d3014a6dd8efd585617264d1ccf8044d8408785f7a`.
  Raw compiler logs retained privately because their build output includes
  a local path; no raw local path is included here.
- Native stderr was 0 bytes, SHA
  `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`.

No actual physical window, desktop input, app process data, strict Windows
host, physical IME/UIA, native confirmed-presented snapshot lane, or full
existing win-rendering/IME suite was tested. No extra native launch or CI.
Issue #161 remains partial, not production qualification.
