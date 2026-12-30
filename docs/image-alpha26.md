# Transparent texels in ordinary Metal images · #269

**Keep the [Kit pilot](https://github.com/pyro-swift/vein-ui-kit/blob/d5fdbed4314f607f8f29f0c41d9a067b902ce11f/tests/window-semantic-svg-mac/README.md#L9-L11) unchanged.** Both stock and staged Blood 0.0.26 let invisible RGB change the scaled white sample by 51 levels. Blood's CPU filters pass the aligned example, but lose the placement-dependent coverage of the original. Request alpha-aware sampling in Blood's ordinary image shader. This experiment changes no runtime or upload policy.

## Reproduce the decision

Run the [headless gate](../scripts/mac-image-alpha26.sh) from the repository root with the [official pin](toolchains.md). It prints a temporary directory containing separate workspaces, caches and native test logs.

```sh
shasum -a 256 -c evidence/blood26-image-alpha/inputs.sha256
scripts/mac-image-alpha26.sh "$BLOOD_PIN" --baseline
scripts/mac-image-alpha26.sh "$BLOOD_PIN"
```

The baseline compares both raw logs with the recorded failures and controls. It exited 0. The last command requires all five tests to pass in each profile. **It exited 1** with four failed comparisons and one passing control test in each. [Stock](../evidence/blood26-image-alpha/stock.log) and [staged](../evidence/blood26-image-alpha/staged.log) results were byte-identical.

[Host, toolchain and raw input hashes](../evidence/blood26-image-alpha/measurements.txt) · Apple M5 Max, macOS 26.5.2 (25F84), arm64. [Blood 5e39bf1](https://github.com/anomalyco/blood/tree/5e39bf1df33b6f948a10ad29dc8060682bf0233d) ran unchanged and with the portable, Mac receipt and image retirement stages at [Vein 8a897ad](https://github.com/pyro-swift/vein-ui/tree/8a897ade830b64897a4034c2859e18e62999c1c8). The [fixture](../fixtures/blood26-image-alpha/alpha_tests.blood) uses one 64 × 32 pt headless window per frame, 1× backing, 100% UI scale, transparent clear and y = 0. [Offscreen submission](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/run.blood#L30-L41) and [BGRA8 readback](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/shell.blood#L901-L908) give no displayed-frame or slot-release authority.

## Bytes and pixels

Each 2 × 1 straight RGBA8 source starts with white `255 255 255 255` or amber `255 128 0 128`. The second texel has zero alpha. A repeats the visible RGB. B uses black for white and blue for amber. These are the actual **BGRA** pixels when drawn at 1 × 1.

| Source | Left edges in px (A, B) | A | B | Target for both |
| --- | --- | --- | --- | --- |
| White | 0, 1 | 188 188 188 128 | 137 137 137 128 | 188 188 188 128 |
| Amber | 0, 1 | 0 66 137 64 | 99 46 99 64 | 0 66 137 64 |
| White | 10.125, 11.125 | 225 225 225 191 | 198 198 198 191 | 225 225 225 191 |
| Amber | 10.125, 11.125 | 0 81 165 96 | 87 70 145 96 | 0 81 165 96 |

Both aligned 2 × 1 controls (x = 2, 4) read `255 255 255 255` or `0 93 188 128` then `0 0 0 0`. The one-byte upload was refused. Window close owns all six ordinary slots per trial (32 bytes of texel payload).

[Metal copies straight bytes into an sRGB texture](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L1957-L2001). The [fragment shader](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shaders.metal.inc#L951-L978) filters straight linear color and alpha separately, then multiplies. At the midpoint, white B therefore contributes 0.5 × 0.5 = 0.25 linear light. Weighting each texel by its own alpha first gives 0.5 for either source. [sRGB encoding](https://www.w3.org/TR/css-color-4/#color-conversion-code) maps those results to 137 and 188. At +⅛ px the physical pixel center lies ⅜ across the box, ¼ of the way between source centers. The visible texel carries ¾ weight.

## Reuse limits

- [Blood image filters](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/image/README.md#L107-L116) can prepare a fixed 1 × 1 straight upload. For both A and B, Lanczos `image.resize` produced RGBA `254 254 254 128` and `255 128 0 64`. Bilinear `image.resample` gave `255 255 255 128` and `255 127 0 64`. Both passed within one level on Metal at x = 6–9. Translating the one-pixel A versions to x = 12.125 and 13.125 left alpha at 128 and 64 instead of 191 and 96. Pre-sizing cannot replace the ordinary sampler here. [Pillow's non-nearest resize](https://pillow.readthedocs.io/en/stable/_modules/PIL/Image.html#Image.resize) also filters in [premultiplied form](https://pillow.readthedocs.io/en/stable/handbook/concepts.html#modes) before converting back. This is an independent source comparison of operation order only.
- [View.image and image_styled](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/view.blood#L3172-L3182) share the [encoder](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/gpu/encode.blood#L859-L877). Its [tint is opacity](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/gpu/abi.blood#L812-L823). [Icon masks](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shaders.metal.inc#L663-L691) support tint, but [icon inputs](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/style.blood#L61-L94) cannot take an uploaded ImageId. [SVG currentColor](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/svg/README.md#L39-L54) still yields a straight surface. Matching masks alone in [#251](ordinary-view-paint26.md) cannot qualify the [real pilot](https://github.com/pyro-swift/vein-ui-kit/issues/182).
- [Ordinary upload and replacement](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/shell.blood#L859-L883) take straight sRGB. The [premultiplied flag](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L6136-L6146) belongs to [external native bindings](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/window/shell.blood#L980-L1011), a separate lifetime. Premultiplying the ordinary input would apply alpha twice.

## Acceptance and retirement

1. For ordinary image IDs in Metal, decode up to four edge-clamped texels, premultiply each in linear light, bilinearly interpolate color and alpha, then apply existing opacity and clip once. Preserve both straight and premultiplied external sampling. Budget at most four reads per fragment, one existing RGBA8 upload and slot per generation, zero extra textures, passes or idle uploads. Keep the [pilot's 128 KiB cap](https://github.com/pyro-swift/vein-ui-kit/blob/d5fdbed4314f607f8f29f0c41d9a067b902ce11f/tests/window-semantic-svg-mac/README.md#L31) across proposed, current and retiring images.
2. Require exact A/B equality within one level of each target, unchanged 1:1 controls and continued refusal of short uploads. Also reject zero dimensions and dimensions above the [Metal limit](https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L1957-L1966). Reject early slot reuse, stale or foreign releases and any loss of [accepted unbind before retirement](mac-image-retirement26.md). Re-run the owned-window retirement gate separately.
3. Before replacing the pilot tint, require every color channel to stay within one level of the verified light and dark frames at 2× and effective 2.5×. The mean absolute coverage error against the original paths must not increase for any role. Keep the verified profile and mesh fallback on failure. Retire any future Vein workaround only when unmodified upstream passes the same tests. Real-window pilot, other tint paths, physical scanout, Windows, Linux and Web remain unqualified here.
