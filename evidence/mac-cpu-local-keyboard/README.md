# Mac CPU local keyboard — compile-only

Parent authority reducer: `849d9724bb46bc400cfb0085727a4f82fda8fb3f`.
Vein base: `2a35232be9c08635c3e165ea626b6a1a4813d402`.
Blood source: `0d07ddcf89721ce27cff19f8a346029fc0f28937`,
UI tree `7111e3714d6d4dee768ee731dde412490493e1c9`.
The build starts from that Git archive and existing reviewed patch stack,
then checks the new shell preimage and exact four after-images in
`patches/blood-v0.0.22-mac-cpu-local-keyboard.*.sha256`.
New patch SHA256 `3cbf5c06faf54233ff4bfd526e4d305578d265556dcd4c13d107598ee29e4389`.
Strict Objective-C syntax including existing shell/Metal/AX source,
plus native fixture compile/link, exited 0. Linked private fixture
SHA256 `df4b3a3a5f8305e966c5ab7b2d30b5207e65680c7177fcc8db3e265deffddada`.

Portable C11 reducer: strict warnings + ASan/UBSan printed
`CPU_LOCAL_AUTHORITY_PASS`, including the fractional native-bound
conflict at unchanged integral extents. Repository invariants 7/7.

No executable was launched. No user window, global keyboard injection,
actual device event, compositor receipt, physical input, product Scene,
NKTM process action or performance claim. The source fixture uses only
one own NSWindow and process-local synthetic NSEvent posts. Its actual
delivery, timestamp domain comparison, visibility and pixel assertions
await independent review followed by a separate bounded native run.

## Independent-review correction (compile-only)

Require actual AppKit visible occlusion state, and register/retain
one exact fixture-owned NSEvent object before posting (no identity
fallback for AppKit copies). Unregistered arrows cannot enter the
private slot; a consumed object cannot be registered again. Revoke
and close release the ticket. The fixture includes unregistered
and duplicate exact event negatives. Final new patch SHA256
`66a1421a00c8a471c85673c5d0382070909df387a1e1e961f5df1adee570157c`.
Fresh exact stage, strict Objective-C source and native fixture link
exited 0; final private binary SHA256
`e57d4a089b0a26129024a7183e8e10a223cb4ce602297550aea033dfd707ee9c`.
No launch, no actual AppKit delivery or identity-preservation claim.
