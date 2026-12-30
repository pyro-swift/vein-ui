# Blood 0.0.27 qualification record

**PARTIAL, 2026-12-30.** The [opt-in profiles](../../docs/blood27.md) are ready for independent replay against exact inputs. Continue using the supported 0.0.26 lane by default. This work leaves [#201](https://github.com/pyro-swift/vein-ui/issues/201), [#204](https://github.com/pyro-swift/vein-ui/issues/204), resource and presentation gates [#20](https://github.com/pyro-swift/vein-ui/issues/20) and [#21](https://github.com/pyro-swift/vein-ui/issues/21), Kit adoption and product qualification open.

## Engine handoff

| Input | Exact identity |
|---|---|
| Vein implementation commit | [`496ff9dba82ea412791a683422dfee25512816dc`](https://github.com/pyro-swift/vein-ui/commit/496ff9dba82ea412791a683422dfee25512816dc) |
| Vein root tree | `e70558595acd5c93a8815595913d7964b2a3305a` |
| `engine/` tree | `59b94a9d746f53fe8c21f662cf3625b0904f565e` |
| `patches/` tree | `d0b9160dddff8380b6112ba25aeeadf4db4f1c7f` |
| `scripts/` tree | `ed4f1ec6ca147665e04b7dfc9d54835e3fe777a3` |
| [Profile lock](../../patches/blood-v0.0.27-profiles.json) SHA-256 | `ebface780b43942f42b3e3f0cb43db7e108bbd333017484e1567c2c4ecc4a307` |
| [Optional D3D11 lock](../../patches/blood-v0.0.27-win-d3d11.lock.json) SHA-256 | `dc409023a9e963666eca9924da006925ae7b7f56d4293e22dff835384919b828` |
| [Blood source](https://github.com/anomalyco/blood/tree/635fdfc3b31d20361847ba01d5da6d3fd8193937) | `635fdfc3b31d20361847ba01d5da6d3fd8193937` |
| Blood `pkg/ui` tree | `e899f50c8da8e98976f5ef6e2c5a22707985cb95` |
| Official `SHA256SUMS.txt` SHA-256 | `7601c4ded26900f8f0223a9a6fa65b8d715552dbe40bd9b4fd11b62ae6e5ca65` |

Pin the implementation commit above. The Engine sources are unchanged from `827a3b0`. The revised staging commands reproduced all 23 derivative UI hashes, including the standalone D3D11 profile. Only the README changed in `patches/` since the initial runs.

Verify the implementation inputs and logs from the **checkout containing this evidence update** with `shasum -a 256 -c evidence/blood27/inputs.sha256`. This includes the reused 0.0.26 patches. The profile lock supplies the exact SHA-256 for each staged UI tree. Verify the official [release artifacts](https://github.com/anomalyco/blood/releases/tag/v0.0.27) using the [Mac hashes](portable.txt) or [Linux and Windows hashes](platform.txt).

## Results and boundaries

| Run | Observed | Limits |
|---|---|---|
| [Portable](portable.txt) | Mac and Linux passed VM consumer 1/1 and native 48/48 before the portable stage. Stock layout and input/AX queries passed 92/92 and 81/81. Staged logical suite 354/354 and ten expected compiler refusals per host. Exact patch and postimage refusals leave stock intact. | **PARTIAL.** Queries overlap. Logical receipt, allocation and 100,000-row counters do not establish compositor performance. |
| [Mac](mac.txt) | Apple Silicon, macOS 26.5.2. Offscreen 7/7 stock and 14/14 combined. Two distinct drawable receipts across resize. Image unbind and lifetime 5/5. Outline notifications 10 stock, 16 active and 29 with posts. The 15-step keyboard witness counted one key and one press. Three observed visibility profiles checked 30 observations each. | **PARTIAL.** AppKit queries, synthetic input and drawable `presentedTime` on owned windows. VoiceOver was off. No physical keyboard, scanout or assistive speech claim. Unassisted non-key restore timed out on both controls. |
| [Linux](linux.txt) | Local x86-64 Ubuntu 26.04 container, Xvfb and llvmpipe. Native shell control 1/1. Upstream C smoke 180 frames including six keys, image replacement, fonts and strokes. The [1280×800 readback](linux-smoke.png) matched stock byte for byte. The Linux file icon maps folders to a solid square. The fire emoji was missing from all 38 installed faces. Mapped X11 window resized from 640×400 to 820×520 and exited on Escape. | **PARTIAL.** Software Vulkan and synthetic X11 input. No physical GPU, Wayland presentation, IME or screen reader qualification. |
| [Windows](platform.txt) | Stock D3D12, optional D3D11 and D3D11 with UIA compiled to x64 objects. Checked all 15 selected native C objects with MinGW headers, plus Blood IR, source selection and exact D3D11 refusal tests. | **PARTIAL.** The Windows banner was derived from the release image, never observed running. No MSVC link, physical host, UIA runtime, D3D11 display authority or input proof. |
| [Web](web.txt) | ABI, trap and render tests passed on stock and five staged profiles. Built three Wasm previews, verified imports and ran Chrome 159 on Apple Metal WebGPU and Canvas 2D, including device loss, composition, measured text, pointer modifiers and scaling. | **PARTIAL.** Headless browser composition with emulated scale changes. No physical display, mobile or long-session resource proof. |

### Framework budgets

The [frozen #56 workload](../../docs/framework-exam-budgets.md) uses a 900×640 pt dashboard, a 280×160 pt list, 40 pt overscan and 100,000 records. The [0.0.27 portable replay](portable.txt) required a type rename and two dependencies in a disposable fixture. Its peaks matched the [0.0.22 portable run](../framework-56-portable/bench.txt). The separate keyed collection replay uses a 320 pt viewport and 80 pt overscan.

| FakeShell peak | 0.0.22 | 0.0.27 | Ceiling |
|---|---:|---:|---:|
| Realized rows | 13 | 13 | 32 |
| Hits | 15 | 15 | 128 |
| Quads | 55 | 55 | 512 |
| Text runs | 37 | 37 | 128 |

The same fixture sources on the supported .26 pin gave identical peaks. The .27 standalone run recorded 2,362 allocations and 52,647,428 cumulative bytes, five allocations and 752 bytes more than .26. Peak process RSS was 39,403,520 bytes on .27 and 38,289,408 on .26. Each result describes a single logical replay.

**PARTIAL.** The .27 native exam must still check cold start (≤1,000 ms), p95 input-to-visible latency (≤100 ms), peak RSS (≤512 MiB), GPU residency and zero leaked leases. The historical .22 Metal measurements apply only to that pin. The 100-window lifecycle check and two-hour soak remain open.

### Open regressions

- [#278](https://github.com/pyro-swift/vein-ui/issues/278) remains reproducible. The [Metal alpha log](mac-alpha.log) was byte-identical on stock and mac-image. The control passed and four filtering assertions failed. Sharp adjoining fills also had one missed sample at 1.25× in the separate ordinary view fixture.
- [#279](https://github.com/pyro-swift/vein-ui/issues/279) remains reproducible. Same-slot field stops retained 38.53125 pt against a fresh 14.21875 pt. Immutable displayed line stops still numbered zero under [#250](https://github.com/pyro-swift/vein-ui/issues/250). The [delayed edit diagnostic](../../docs/mac-field-route26.md) still drops one of eight edits across a pending update. These diagnostic assertions deliberately reproduce limitations.
- [#277](https://github.com/pyro-swift/vein-ui/issues/277) and [#274](https://github.com/pyro-swift/vein-ui/issues/274) still require the optional Mac outline, visibility and wake paths. The serial gate compared positive and negative controls.

### Additional replay details

Use the workspace members, compiler and caches from [prepare-blood27.sh](../../scripts/prepare-blood27.sh), with a new workspace and database per profile. Run the [primary commands](../../docs/blood27.md#reproduce-locally) first.

- For immutable line diagnostics, copy `fixtures/blood26-line-stops/{package,line_tests,mac_tests}.blood` into a new `sample` workspace member on stock and mac. Run `blood test sample/ --engine native --timeout 30 --show-output`. Both profiles passed eight diagnostics.
- For controlled hover, copy `fixtures/controlled-hover26/controlled_wheel_repick_tests.blood` into `pkg/ui/routing/` on stock and test that file with `--engine native`. The one failed assertion is the stable row repick. The combined offscreen profile exercises the corrected path.
- Replay the native half of [font-roles26.sh](../../scripts/font-roles26.sh) with `mac-font` and 0.0.27 std. Use the same headless Inter, IBM Plex Mono and CoreText ink probes. The [scale fixture](../../fixtures/blood26-native-scale/) ran its offscreen test with the receipt effect and hidden `exact_gate.blood` on `mac-exact`. For the [paint fixture](../../fixtures/blood26-view-paint/), use the two setups in [mac-view-paint26.sh](../../scripts/mac-view-paint26.sh) on 0.0.27 stock and `mac-kit`, including 0.0.27 SVG and XML members.
- Rollback checks reran the 0.0.26 D3D11 staging test, accepted-frame gate and image-alpha baseline. The original negative alpha results remain intact.
