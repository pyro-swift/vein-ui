# Blood 0.0.27 qualification record

**Partial, 2026-12-30.** The [opt-in profiles](../../docs/blood27.md) are ready for independent replay against exact inputs. Continue using the supported 0.0.26 lane by default. This work leaves [#201](https://github.com/pyro-swift/vein-ui/issues/201), [#204](https://github.com/pyro-swift/vein-ui/issues/204), resource and presentation gates [#20](https://github.com/pyro-swift/vein-ui/issues/20) and [#21](https://github.com/pyro-swift/vein-ui/issues/21), Kit adoption and product qualification open.

## Engine handoff

| Input | Exact identity |
|---|---|
| Vein implementation commit | [`6bc27ac5fda4bab0cca83ab831b86f834fa174c2`](https://github.com/pyro-swift/vein-ui/commit/6bc27ac5fda4bab0cca83ab831b86f834fa174c2) |
| Vein root tree | `2daf86431c78d5bbf58bc6ec5480bed56cc6e6a1` |
| `engine/` tree | `59b94a9d746f53fe8c21f662cf3625b0904f565e` |
| `patches/` tree | `2d3209fe77db15e0d78516c69731586c10333b0a` |
| `scripts/` tree | `0e3ed4edc93668d0d884beb868c79398be7d8d43` |
| [Profile lock](../../patches/blood-v0.0.27-profiles.json) SHA-256 | `ebface780b43942f42b3e3f0cb43db7e108bbd333017484e1567c2c4ecc4a307` |
| [Optional D3D11 lock](../../patches/blood-v0.0.27-win-d3d11.lock.json) SHA-256 | `dc409023a9e963666eca9924da006925ae7b7f56d4293e22dff835384919b828` |
| [Blood source](https://github.com/anomalyco/blood/tree/635fdfc3b31d20361847ba01d5da6d3fd8193937) | `635fdfc3b31d20361847ba01d5da6d3fd8193937` |
| Blood `pkg/ui` tree | `e899f50c8da8e98976f5ef6e2c5a22707985cb95` |
| Official `SHA256SUMS.txt` SHA-256 | `7601c4ded26900f8f0223a9a6fa65b8d715552dbe40bd9b4fd11b62ae6e5ca65` |

Use the named implementation commit to resolve the root tree. This evidence and documentation follow in a separate commit. The Engine sources are unchanged from `827a3b0`. From the checkout containing this record, run `shasum -a 256 -c evidence/blood27/inputs.sha256`. The manifest includes all effective profile inputs, including reused 0.0.26 patches. The profile lock supplies the exact SHA-256 for each staged UI tree. Verify the official [release artifacts](https://github.com/anomalyco/blood/releases/tag/v0.0.27) using the [Mac hashes](portable.txt) or [Linux and Windows hashes](platform.txt).

## Results and boundaries

| Run | Observed | Limits |
|---|---|---|
| [Portable](portable.txt) | Mac and Linux passed VM consumer 1/1 and native 48/48 before the portable stage. Stock layout and input/AX queries passed 92/92 and 81/81. Staged logical suite 354/354 and ten expected compiler refusals per host. Exact patch and postimage refusals leave stock intact. | Queries overlap. Logical receipt, allocation and 100,000-row counters do not establish compositor performance. |
| [Mac](mac.txt) | Apple Silicon, macOS 26.5.2. Offscreen 7/7 stock and 14/14 combined. Two distinct drawable receipts across resize. Image unbind and lifetime 5/5. Outline notifications 10 stock, 16 active and 29 with posts. The 15-step keyboard witness counted one key and one press. Three observed visibility profiles checked 30 observations each. | AppKit queries, synthetic input and drawable `presentedTime` on owned windows. VoiceOver was off. No physical keyboard, scanout or assistive speech claim. Unassisted non-key restore timed out on both controls. |
| [Linux](linux.txt) | Local x86-64 Ubuntu 26.04 container, Xvfb and llvmpipe. Native shell control 1/1. Upstream C smoke 180 frames including six keys, image replacement, fonts and strokes. The [1280×800 staged readback](linux-smoke.png) shows a star, followed by two white rectangles in the folder and fire emoji slots. Icon fidelity remains unverified. Mapped X11 window resized from 640×400 to 820×520 and exited on Escape. | Software Vulkan and synthetic X11 input. No physical GPU, Wayland presentation, IME or screen reader qualification. |
| [Windows](platform.txt) | Stock D3D12, optional D3D11 and D3D11 with UIA compiled to x64 objects. Checked all 15 selected native C objects with MinGW headers, plus Blood IR, source selection and exact D3D11 refusal tests. | **Partial.** The Windows banner was derived from the release image, never observed running. No MSVC link, physical host, UIA runtime, D3D11 display authority or input proof. |
| [Web](web.txt) | ABI, trap and render tests passed on stock and five staged profiles. Built three Wasm previews, verified imports and ran Chrome 159 on Apple Metal WebGPU and Canvas 2D, including device loss, composition, measured text, pointer modifiers and scaling. | Headless browser composition with emulated scale changes. No physical display, mobile or long-session resource proof. |

### Open regressions

- [#278](https://github.com/pyro-swift/vein-ui/issues/278) remains reproducible. The [Metal alpha log](mac-alpha.log) was byte-identical on stock and mac-image. The control passed and four filtering assertions failed. Sharp adjoining fills also had one missed sample at 1.25× in the separate ordinary view fixture.
- [#279](https://github.com/pyro-swift/vein-ui/issues/279) remains reproducible. Same-slot field stops retained 38.53125 pt against a fresh 14.21875 pt. Immutable displayed line stops still numbered zero under [#250](https://github.com/pyro-swift/vein-ui/issues/250). The delayed edit diagnostic still drops one of eight edits across a pending update. These diagnostic assertions deliberately reproduce limitations.
- [#277](https://github.com/pyro-swift/vein-ui/issues/277) and [#274](https://github.com/pyro-swift/vein-ui/issues/274) still require the optional Mac outline, visibility and wake paths. The serial gate compared positive and negative controls. No two-hour soak or cross-platform residency thresholds were evaluated.

### Additional replay details

Use the workspace members, compiler and caches from [prepare-blood27.sh](../../scripts/prepare-blood27.sh), with a new workspace and database per profile. Run the [primary commands](../../docs/blood27.md#reproduce-locally) first.

- For immutable line diagnostics, copy `fixtures/blood26-line-stops/{package,line_tests,mac_tests}.blood` into a new `sample` workspace member on stock and mac. Run `blood test sample/ --engine native --timeout 30 --show-output`. Both profiles passed eight diagnostics.
- For controlled hover, copy `fixtures/controlled-hover26/controlled_wheel_repick_tests.blood` into `pkg/ui/routing/` on stock and test that file with `--engine native`. The one failed assertion is the stable row repick. The combined offscreen profile exercises the corrected path.
- Replay the native half of [font-roles26.sh](../../scripts/font-roles26.sh) with `mac-font` and 0.0.27 std. Use the same headless Inter, IBM Plex Mono and CoreText ink probes. The [scale fixture](../../fixtures/blood26-native-scale/) ran its offscreen test with the receipt effect and hidden `exact_gate.blood` on `mac-exact`. For the [paint fixture](../../fixtures/blood26-view-paint/), use the two setups in [mac-view-paint26.sh](../../scripts/mac-view-paint26.sh) on 0.0.27 stock and `mac-kit`, including 0.0.27 SVG and XML members.
- Rollback checks reran the 0.0.26 D3D11 staging test, accepted-frame gate and image-alpha baseline. The original negative alpha results remain intact.
