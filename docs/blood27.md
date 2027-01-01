# Blood 0.0.27 opt-in qualification

[Vein #283](https://github.com/pyro-swift/vein-ui/issues/283) adds a separate staging path for [official v0.0.27](https://github.com/anomalyco/blood/releases/tag/v0.0.27). The default portable pin stays at [0.0.26](toolchains.md). The [results and exact Kit handoff](../evidence/blood27/README.md) distinguish exercised profiles from unverified physical targets. Keep downstream locks unchanged until their own gates pass.

**Mac live search remains blocked.** Both ordinary and outline E01 lost accepted text during a 1 Hz update. See the [0.0.27 overlap and stale-binding controls](mac-field-route27.md).

## Reproduce locally

Use Git, Python 3.9+, Bash, shasum, Clang and the matching release on Apple Silicon or Linux x86-64. Linux needs both `clang` and `clang-23` on PATH for upstream C ABI tests, even with a different `BLOOD_CC`. Run outside other native timing gates. Fetch once, then run the scripts offline.

```sh
case "$(uname -sm)" in
  'Darwin arm64') platform=macos-arm64 ;;
  'Linux x86_64') platform=linux-x86_64 ;;
  *) exit 2 ;;
esac
pin=$(mktemp -d)
gh release download v0.0.27 -R anomalyco/blood -D "$pin" \
  -p "blood-0.0.27-$platform.tar.gz" -p SHA256SUMS.txt -p UPGRADE.md -p api-diff.txt
git clone --depth 1 --branch v0.0.27 https://github.com/anomalyco/blood.git "$pin/source"
scripts/qualify-blood27.sh "$pin"
```

The [setup](../scripts/prepare-blood27.sh) checks the release manifest, target archive, upgrade notes, API diff, source commit, UI tree, fresh compiler and sysroot, and exact host banner. A VM-only `ui.doc` consumer tests grapheme-safe UTF-16 replacement. A native `ui.Scene` consumer and the untouched phase-zero and slab suites then run on stock. Only after these pass does the gate create derivatives. The portable suite includes explicit compiler refusals and a 100,000-row logical replay with a 320 pt viewport and 80 pt overscan. See the [separate frozen framework exam](../evidence/blood27/README.md#framework-budgets) for the 280×160 pt list and 40 pt overscan.

| Additional command | Scope |
|---|---|
| `scripts/qualify-blood27.sh "$pin" --focus` | Native focus and fill tests on portable, Mac field and both Web hover profiles. No display or browser required. |
| `scripts/qualify-blood27.sh "$pin" --mac` | Offscreen keyboard, resize, text, controlled wheel and delayed edit diagnostics |
| `scripts/run-mac-onscreen-gates.sh "$pin" --blood27` | Serial owned Metal windows, accepted frame, image retirement, outline actions and visibility |
| `scripts/mac-image-alpha26.sh "$pin" --blood27` | Independent Metal alpha acceptance test. Currently exits 1 for four failures on both profiles |
| `scripts/qualify-blood27.sh "$pin" --web` | Node ABI, render and trap checks on stock and all Web profiles, plus text and font controls |
| `scripts/web-blood27.sh "$pin"` | Local Wasm previews, import checks, matched stock and staged host comparisons. Set `WASM_CLANG` and `WASM_LD` if needed |
| `scripts/web-blood27.sh "$pin" --popup-exit` | [Non-modal Tab handoff and modal button traversal](../fixtures/web-popup-nav27/README.md#leaving-an-anchored-popup-on-tab-372) |
| `scripts/web-blood27.sh "$pin" --choices` | Build the [list ownership and editor key replay](../fixtures/web-choices27/README.md) for old and new Web hosts |
| `scripts/web-blood27.sh "$pin" --browser` | Same build and loopback-only browser probes using local `CHROME` and `PLAYWRIGHT_MODULE`. See [Web evidence](../evidence/blood27/web.txt) for tested GPU flags |

## Stage a consumer

After the controls pass, use a fresh archive for each desired profile. The [manifest](../patches/blood-v0.0.27-profiles.json) names each predecessor, ordered patches, effective patch digests and complete UI postimage. Entries in `native` read `blood-v0.0.27-<name>.patch` directly; other layers reuse existing 0.0.26 patch bytes. An explicitly aliased `patch_fragments` entry selects a bounded byte range and exact file header from an immutable source patch, checking both source and fragment digests before applying it. This allows native profiles to reuse the shared group-admission file diff without importing Web transport or changing the historical Web patch. A `.rebase.patch` is a small unified diff applied to a **temporary copy of the old patch** where the upstream context or implementation changed. The new stage never runs an old stage script.

```sh
ws=$(mktemp -d)
git --no-replace-objects -C "$pin/source" archive 635fdfc3b31d20361847ba01d5da6d3fd8193937 \
  pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$ws"
python3 scripts/stage-blood27.py "$ws" portable
# Optional extension in this same workspace, before adding UI fixtures
python3 scripts/stage-blood27.py "$ws" mac-outline --from portable
```

By default each profile starts from stock. `--from` accepts only a verified ancestor of the requested profile. The UI digest hashes the sorted relative filenames under `pkg/ui` in UTF-8, each followed by NUL and the raw SHA-256 of its contents.

Both 0.0.27 staging commands use [the same checks](../scripts/blood27_stage.py). They reject symlinks in the package and Git checkouts including `pkg/.git` before staging. They verify the complete input, apply changes to a private copy and check each derived UI digest before replacing the disposable UI directory. The receipt identifies the exact manifest bytes used.

Copy test-specific files afterwards. Discard the workspace to roll back, then run the [0.0.26 quickstart](toolchains.md#quickstart). No installed toolchain or shared checkout needs patching.

### Carry inventory from 0.0.26

The upgrade guide changes the horizontal inset and natural size of bordered Scroll and List. The API diff adds field-stop data, document limits, alert APIs and text run size accessors. The Web host now retires trapped instances and has a new offscreen presentation pass. The package grants in the exercised workspaces need no migration. Cache and ABI versions changed, so the gates use fresh caches and complete builds.

| Profile | Patches and decision |
|---|---|
| `portable`, `portable-tests` | Reuse composite. Rebase layout-environment to preserve prepared field stops and native border sizing, including mirrored placement. The test-only staged-style-tests patch checks 488-byte Style after the untouched stock 456-byte assertions pass. |
| `hover` | Rebase controlled-hover for FieldStopHost. Stock still leaves the previous row hovered under a stationary pointer. |
| `mac`, `mac-trace` | Rebase mac-receipts at the new atlas idle wait. Failed waits drop the armed receipt. The optional mac-accepted-frame trace records drawable presentation time. |
| `mac-hierarchy`, `mac-active`, `mac-outline` | Keep mac-hierarchy → mac-active → mac-outline-posts for virtual rows, the keyboard owner and notifications. The two `-trace` variants add frame observation. Visibility and restore remain separate host adapters under [#277](https://github.com/pyro-swift/vein-ui/issues/277) and [#274](https://github.com/pyro-swift/vein-ui/issues/274). |
| `mac-field`, `mac-outline-field` | Add [bound field delivery](mac-field-route27.md#opt-in-field-profiles) to `mac` or `mac-outline`. The headless gate is `scripts/mac-field-candidate27.sh "$pin" --profiles`. |
| `mac-image`, `mac-font`, `mac-exact` | Reuse mac-image-retirement, mac-variable-font or mac-exact-view separately after receipts. These address accepted-unbind lifetime, font weight and document backing. [Image filtering](https://github.com/pyro-swift/vein-ui/issues/278) and [same-slot geometry](https://github.com/pyro-swift/vein-ui/issues/279) still fail independently. |
| `mac-kit` | Combined offscreen stress profile with outline, retirement, variable font and controlled hover. No Kit package or product was staged. |
| Historical diagnostics | Keep mac-cover-probe, mac-navigation-probe and line-route on 0.0.26 only. The probes were test-only, and the isolated [line trial](line-route26.md) never entered the consumer profile. Zero immutable displayed stops persist under [#250](https://github.com/pyro-swift/vein-ui/issues/250). |
| `web-measured` | Rebase web-triangles and web-measured-text on the new presentation and trap paths. Keep the existing web-triangle-aa correction. |
| `web`, `web-font` | Optionally reuse web-font-set. Rebase web-backing-scale, web-composition and [web-composite-keys](https://github.com/pyro-swift/vein-ui/issues/254), then reuse [web-pointer-modifiers](https://github.com/pyro-swift/vein-ui/issues/259). Both `-hover` variants include controlled-hover. |
| `win-uia`, `win-d3d11`, `win-d3d11-uia` | Reuse win-uia-incarnation on request. The optional win-d3d11 patch has a new source lock and package-relative include. Physical Windows authority remains open. |

No compatibility patch is retired on the strength of a successful compile. Use the matching stock regression and paired profile evidence for [#204](https://github.com/pyro-swift/vein-ui/issues/204).

### Windows

Stock Windows selects D3D12. Use the [existing public renderer pin](../patches/blood-v0.0.27-win-d3d11.lock.json) only for the separate D3D11 diagnostic. Start from a **fresh stock** archive, before applying portable patches. Set `renderer` to a local Git repository containing the pinned commit.

```sh
python3 scripts/test-stage-win-d3d11.py "$ws" "$renderer" --blood-version 0.0.27
python3 scripts/stage-win-d3d11.py "$ws" "$renderer" --blood-version 0.0.27
python3 scripts/stage-blood27.py "$ws" win-d3d11-uia --from d3d11
```

The standalone .27 D3D11 step requires the full `stock` digest and checks the full `d3d11` postimage before publishing. Both include files outside the Windows-specific manifests. Use `win-d3d11` to omit the provider guard. The separate C regression in an x64 Visual Studio shell is `scripts/win-uia-incarnation.ps1 -BloodSource <source> -BloodVersion 0.0.27`. [Windows object checks](../evidence/blood27/platform.txt) leave the runtime banner, native UIA action and displayed D3D11 input gates pending.

## Optional focus fill

Until [Blood #13191](https://github.com/anomalyco/blood/issues/13191) has an equivalent upstream fix, stage a locked `-focus` profile in a disposable workspace, for example:

```sh
python3 scripts/stage-blood27.py "$workspace" portable-focus --from portable
```

Only styles with `focus_preserves_fill: true` ignore keyboard focus when resolving quad fills. Press, hover, focus rings, borders and ink keep their previous rules. Subtree hover still restricts explicit colors without suppressing the unstyled button’s press fallback.

The [manifest](../patches/blood-v0.0.27-profiles.json) lists exact predecessors, including the Mac trace variants. To roll back, omit the field and rebuild from the original profile. Retire the patch and its profile entries when the upstream implementation passes the [state and layout checks](../fixtures/blood27-focus-fill/fill_tests.blood).

## Optional encoded sRGB quad composition

[Blood #1454](https://github.com/anomalyco/blood/issues/1454) tracks an opt-in blend space. The compatibility profiles ending in `-focus-srgb` add `Style.srgb_blend` (default `false`) and an independent quad flag without changing the existing color or frame ABI. The opt-in applies to plain surface quads, including their resolved interactive colors and antialiasing, not gradients, glass, vibrancy, frost, glyphs, or focus rings.

The Mac profiles additionally provide a lazy Metal pipeline for encoded sRGB source-over over opaque pixels on Apple-family GPUs. The shader reads the actual destination, rather than a theme-derived background. Other targets, transparent destinations and split transparent overlay surfaces retain their original blending; this is not a portable promise of CSS composition. The ordinary quad pipeline retains its original shader path and draw order. The staged Mac shader source is rebuilt at runtime by Blood after the existing embedded library digest check detects the change.

```sh
scripts/mac-srgb-blend27.sh "$pin"
```

The regression checks marker emission for rest, hover, press and focus states, style layout, exact legacy behavior, mixed draw ordering and nonopaque fallback. It renders a black 80% scrim over two distinct opaque backgrounds, then a second translucent quad over that result. An exact matrix covers all 256 destination byte codes per RGB channel, three source colors and four alpha values. The Metal pipeline is fixed to BGRA8Unorm_sRGB; the shader explicitly recovers the stored destination byte and rounds the resulting encoded output before the hardware store, avoiding transfer-conversion rounding discrepancies. No float-target behavior is changed. No physical display or other backend qualification is implied. To roll back, omit the new field and rebuild with the predecessor profile. Remove these profiles when a pinned upstream implementation passes equivalent checks.

## Optional browser lifecycle

The two choices lifecycle leaves add [explicit startup and accepted application state](../fixtures/web-lifecycle27/README.md). They are opt-in Web profiles; native pins and all predecessor profiles remain unchanged.

The ordinary lifecycle leaf has an independent [focus-owned popup navigation profile](../fixtures/web-popup-nav27/README.md).

The optional [shared multiple-list declaration](../fixtures/multi-list27/README.md) adds the same multiplicity field to the Mac orphan-focus leaf and qualifies the existing Web choice semantics.

The next Mac semantic opt-in qualifies [select-only choice relations](../fixtures/select-only27/README.md) without extending control authority or the native AX ABI.

The [Web choice-owner opt-in](../fixtures/choice-owners27/README.md) qualifies the same accepted relation and independent passive list names through an optional, non-actionable semantic plane.

The [field owner opt-in](../fixtures/field-owners27/README.md) adds independent required and invalid states to the existing editor, with accepted hint and feedback relations on Web. The Mac proof covers the logical semantic tree, not the platform accessibility bridge.

The [common Web role profiles](../fixtures/web-common-roles27/README.md) combine the accepted choice and field declarations, measured layout and partial reveal on both ordinary and registered-font Web. The [editable successors](../fixtures/editable-key27/README.md) add the persistent editable list capability, explicit empty-field Backspace and browser composition event handling.

## Optional layered rounded shadows

The `-focus-srgb-shadows` profiles add [ordered box shadows](https://github.com/anomalyco/blood/issues/5379). Replace the old `Style.shadow_layers` array with one `View.shadow_layer` call per layer, front first. Call immediately after a surface leaf or at the start of a container, before its children.

```blood
let st = v.style(ui.Style { bg: .Some(ui.Color.srgb(240u8, 240u8, 240u8, 1.0)), radius: 8.0 })
v.rect("card", ui.Box { style: st, w: .Fixed(80.0), h: .Fixed(40.0) })
if ui.LAYERED_SHADOWS {
    assert v.shadow_layer(ui.ShadowLayer { x: 2.0, y: 4.0, blur: 8.0, spread: 1.0, color: ui.Color.srgb(0u8, 0u8, 0u8, 0.2) })
    assert v.shadow_layer(ui.ShadowLayer { inset: true, spread: 1.0, color: ui.Color.srgb(255u8, 255u8, 255u8, 0.2) })
}
```

The return value reports declaration acceptance, not rendering. Missing targets, closed groups with children, non-surface nodes, non-finite geometry or alpha and negative blur return false. Transparent layers are accepted no-ops. Only Mac shadow profiles set `ui.LAYERED_SHADOWS`. Use ordinary rounded surfaces, including rectangles, capsules and circles. Squircle, glass, vibrancy and frost are not qualified. Web and Windows shadow profiles accept the same declarations but emit no layered primitives. Use the existing `shadow_blur`, `shadow_dy` and `shadow_alpha` fallback there, not both paths together. `Style.srgb_blend` independently selects encoded blending over opaque destinations.

Distances scale with the surface in logical points. Signed spread modifies the caster before convolution (Gaussian sigma = blur / 2). Outer shadows exclude the caster even under transparent fills. Insets draw after the body, inside its border. Each group paints back to front. The finite-caster blur uses analytic rectangle integration and numerical corner quadrature, not an exact browser kernel.

There is no per-surface count limit. The declaration owns an ordered vector indexed by node, not a list in every style. A single cursor skips culled rows; encoding costs O(nodes + layers) for shadow traversal and one extra 80-byte quad per emitted layer. Style stays 488 bytes. Storage grows with active layers and reuses capacity; `Scene.trim()` can release excess after a large frame. Normal memory, frame and GPU resource limits still apply. Memo replay rebases ownership. Removed nodes do not carry this declaration-only paint into exit ghosts.

```sh
scripts/mac-layered-shadows27.sh "$pin"
```

The gate covers 513 mixed layers, order, opacity, scale, warm allocation counts, removal, trim, memo replay, skipped owners, live targets, focus and GPU ABI. Offscreen Metal checks 48 distinct stripes at 1x and 2x, transparent cutouts, signed spread, inset masks, finite blur against an independent integral and existing sRGB behavior. A headless Web-profile control checks fallback, not browser pixels. Roll back by removing the calls and using the predecessor profile. Retire the patch when upstream passes equivalent checks.
