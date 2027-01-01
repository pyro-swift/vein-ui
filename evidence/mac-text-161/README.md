# Mac retained text verification (#161)

Use Blood 0.0.22 and the frozen engine d9ca396. The [headless run](results.txt)
covers both themes with OutlineText and CoreText, each with and without
accessibility staging. Run `scripts/mac-a11y.sh <pin> --headless-text22`.
Compare title regions, field value and placeholder to aligned empty
controls. Removing each string individually failed at the expected pixel
assertion. These checks establish ink visibility only. Missing-glyph
boxes could still pass.

Run `scripts/run-mac-onscreen-gates.sh <pin> --live-text22` for the
[AppKit test](live-tests.txt). It applies composition, cancellation,
commit and undo via session APIs in a standard window. After each confirmed
edit it tabs away and compares a snapshot against filled, empty and
placeholder rows. Both themes passed. This does not exercise a physical
keyboard, OS input method or clipboard.

The manifests cover the staged [headless](text-sources.sha256) and
[windowed](live-sources.sha256) sources independently.
