# Windows headless text panel (#161)

Windows headless replay on 2d28fef, Blood v0.0.22, frozen engine
`d9ca396dce89a8abe72f283d24856e9f27085314`. Run
`scripts/win-host.ps1 -HeadlessText22` with the qualified pin.
For this isolated Windows run the engine tar was archived at that
revision locally and copied instead of requiring repository history.
The Windows workspace omits unrelated windowed host tests.

The [probe](../../fixtures/native-text/win.blood.in) checks two themes
and six paths per invocation, including DirectWrite, offscreen and
accessibility staging. The [shared checks](../../fixtures/native-text/panel.blood.inc)
compare ink and blank regions after 241 × 181 readback. Both the native test
and standalone executable passed with BLOOD_UI_FORCE_WARP unset and set to 1.
The default adapter was not identified. This does not qualify physical
display, glyph identity, fallback font choice or live editing.

Selected output and SHA-256 digests from the staged manifest follow.

```text
ok listed=0 picked=1 executed=1 passed=1 failed=0 skipped=0 refused=0
ok listed=0 picked=1 executed=1 passed=1 failed=0 skipped=0 refused=0
WIN_HEADLESS_TEXT_OK
33b0d67c4184c4e9de9f3d7a905469058e748107fe200a72a18d44f071046591  text_probe.blood
1353d2012de0cd7137484bb6008bc9803404ec297fa855ec78e6789377cb7624  text-probe.exe
c2126a3dcee206c40d7cc2f692b40ea5d200628b51aa944fc9017a485e36823c  blood.exe
c7fcd24820b1153a14baca8e3bcf02f985ccaac5381e4766b3aa3bb67ef456dd  sysroot.k2
```
