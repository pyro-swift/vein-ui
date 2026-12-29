# Blood 0.0.26 ordinary Runner text regression

Run on macOS arm64 with the verified official pin:

```sh
scripts/mac-ordinary-text.sh <pin>
```

The headless ordinary `ui.app.Runner` uses the same host measurement and retained paint path as a desktop consumer. The synthetic fixture compares native Hug widths of 18pt narrow and wide labels with native text advances; checks right-aligned 13pt numbers and distinct CJK text against actual BGRA readback; then clears all labels and requires the original blank pixels. It exercises 1× and 2× backing, no visible window and no new renderer or font installation.

The CJK pair comparison detects identical missing-glyph boxes, not complete glyph coverage or font-family provenance. This regression does not qualify physical display, IME, fractional backing, all host platforms, arbitrary registered fonts or the separate Tree adapter routes.

Related: #161, #172, #174. All remain open for their broader native and cross-platform acceptance.
