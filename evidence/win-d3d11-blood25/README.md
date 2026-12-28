# Enable a build-time D3D11 renderer for Blood v0.0.25

Coordination draft for [Blood #8917](https://github.com/anomalyco/blood/issues/8917), related to [Blood #2752](https://github.com/anomalyco/blood/issues/2752). Vein tracks this temporary overlay in [#204](https://github.com/pyro-swift/vein-ui/issues/204) alongside the [Blood .25 migration](https://github.com/pyro-swift/vein-ui/issues/201). Nothing is submitted upstream by this change.

The D3D11 renderer is the work of [vertopolkaLF](https://github.com/vertopolkaLF/blood-ui-d3d11/tree/v0.1.0). Its MIT native source at `415fa115a1b23ec2ff1b4430134447b8d0c219b1` was reused without importing the replacement UI package. Original Anomaly code also retains its MIT notice.

## Reproduction

On Blood v0.0.25 (`427981f4d5a53da52eaa1f70b75170bd23c2de46`), an ordinary Windows UI window at 960×680 physical pixels updates its counter label once per second. UI Automation observes those label changes and a pause; it does not witness compositor presentation. The original Win32 shell, DirectWrite and UIA source are unchanged. Only the renderer/link selection, unavailable shader-reload capability and compatibility of the native renderer with the current ABI are changed.

| Renderer, same AMD Windows machine | Live CPU (% of one core) | Paused CPU |
|---|---:|---:|
| Stock D3D12 hardware | 93.54 | 97.33 |
| Stock D3D12 WARP | 6.11 | 0.00 measurable |
| Experimental D3D11 hardware (WARP false) | 0.00 measurable | 0.00 measurable |

The D3D11 run advanced 13 UIA-observed ticks during 12.016 seconds and zero during a 5.008-second pause. Private working set was 21.75 MiB live, RSS 42.98 MiB, private commit 41.70 MiB. Normal exit and executable SHA256 before/after matched. A 0.00 reading means no measurable CPU-time advance at the measurement resolution, not literally zero work.

The D3D12 hardware lane's dominant thread was outside the window thread. These data identify a renderer-path difference on one AMD machine, not a complete driver root-cause diagnosis or a general vendor benchmark.

## Proposed integration checklist

- [x] Reproduce #8917's renderer-only seam using current .25 and the author's pinned MIT source.
- [x] Link only the selected native renderer and graphics library; keep original host, text, UIA and ordinary UI application source.
- [x] Explicitly disable the unsupported async shader-reload capability; the experimental renderer neither accepts reload requests nor invokes readiness callbacks.
- [x] Verify actual hardware (not WARP), UIA-observed live ticks, pause and clean close.
- [ ] Agree with the author and maintainers on a build-time renderer selector, defaulting to D3D12, with native-source/FFI permission and exact version compatibility checks. The attached reproduction patch manually selects a renderer in an isolated package; it does not invent a public package schema.
- [ ] Qualify latest-frame readback and alpha/PNG regression, ClearType, DComp gamma-premultiplied transparency, native resize/DPI/recovery, UIA/IME/clipboard, shader capabilities, multi-window lifetime and Intel/NVIDIA/AMD driver coverage before shipping or changing defaults.
- [ ] Retain renderer authorship and source/license notices in any coordinated integration.

The small reproduction delta uses the existing D3D11 latest-frame buffer and Blood's .25 straight-alpha PNG conversion. Those specific readback/alpha paths were not independently qualified in this native tick run. ClearType remains grayscale here. No full application or feature-parity claim.

## Carry and removal

[Reproduction instructions](REPRODUCE.md) use the versioned [patch](../../patches/blood-v0.0.25-win-d3d11.patch) and exact stage manifests. [Aggregate native results](results.json) accompany the same source, workspace and probe. This is pristine Blood .25 only: it is not the .22 Vein receipt adapter, does not migrate Kit/Aortask, and does not change the stock build. The stage script retains the .22 default.

Remove the .25 experimental patch, lock and checksum manifests and its version selector when an equivalent supported upstream renderer path is released and passes the ordinary Vein receipt/input, visual and performance gates. Keep the historical evidence and source attribution. Coordinate with the renderer author through #8917; no second renderer or ownership claim.
