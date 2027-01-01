# Native text regression checks (#161)

Use Blood 0.0.22 with the frozen engine d9ca396. Each script assembles its
platform entry and the same panel in a disposable workspace. Compare ink
against an empty control at the same horizontal offset. Empty trailing
regions must match. A successful submission alone cannot satisfy a test.

| Platform | Command | Evidence |
|---|---|---|
| macOS | `scripts/mac-a11y.sh <pin> --headless-text22` | [OutlineText, CoreText and four missing-string controls](../../evidence/mac-text-161/README.md) |
| Linux | `scripts/linux-host.sh <pin> --headless-text22` | [OutlineText and FreeType on llvmpipe](../../evidence/linux-text-161/README.md) |
| Windows | `scripts/win-host.ps1 -Pin <pin> -HeadlessText22` | [OutlineText and DirectWrite with default and forced WARP](../../evidence/win-text-161/README.md) |

All three cover both themes and accessibility staging. The Mac live
test separately exercises composition, cancellation, commit and undo.
Readback verifies visible regions. Glyph identity, font fallback, physical
input and compositor timing need their own checks. See the earlier
[prepared packet](../../evidence/prepared-text-161/README.md) and
[Windows compatibility](../../evidence/win-compat-text-161/README.md)
evidence for payload validation.
