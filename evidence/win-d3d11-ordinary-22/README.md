# Ordinary Windows D3D11 experiment

The explicit D3D11 overlay keeps Blood 0.0.22's ordinary window, DirectWrite, UIA, IME, and Vein's current input/receipt contracts. It selects another implementation of the existing native `ui_gpu_*` seam. D3D12 remains the default.

## Source and scope

- Blood source `0d07ddcf89721ce27cff19f8a346029fc0f28937`
- Canonical Vein Windows stock patch chain at `ab200086afc36cf844ce6aabbfe51478b114e475`; identical patch bytes when this overlay was authored
- [blood-ui-d3d11 v0.1.0](https://github.com/vertopolkaLF/blood-ui-d3d11/tree/v0.1.0), commit `415fa115a1b23ec2ff1b4430134447b8d0c219b1`, native tree `63c53dcb64cf92cdf9ff66f8253244e5e69895bb`
- MIT: retain the renderer's `native/LICENSE` and original Anomaly `native/BLOOD-LICENSE.txt`. The stage imports only its native renderer directory, not the replacement Blood package. It does not execute the upstream shader generator or other build helpers.
- The external upstream [renderer-selection proposal](https://github.com/anomalyco/blood/issues/8917) remains open. The experiment is not a Blood 0.0.25 port.

The existing Vein DXGI witness reducer and native receipt mailbox are adapted to the D3D11 draw submission token (real native fence, or conservative event-query completion). An exact `GetLastPresentCount` transition and matching `GetFrameStatistics` timestamp are necessary for Displayed. Draw completion alone is insufficient. Geometry and device replacement retire pending receipts; stale/foreign/injected input cannot acquire displayed authority. The separate strict GPU-custody test profile is deliberately unavailable on this renderer. No fabricated custody or native image ACK is returned.

## Stage explicitly

After the exact ordinary Windows patch chain used by `scripts/win-gate.ps1` (through `win-input-authority`):

```text
python3 scripts/stage-win-d3d11.py <fresh-staged-blood-workspace> <local-renderer-git-checkout>
```

The renderer checkout must contain the pinned commit, and no network access is performed. All canonical preimages, immutable Git native tree bytes and renderer/host postimages are checked. Compile with the same pinned Blood .22 toolchain. The ordinary Windows stage/build script is unchanged.

```text
python3 scripts/test-stage-win-d3d11.py <canonical-staged-blood-workspace> <local-renderer-git-checkout>
```

Portable stage verification passed: exact postimages, refusal of repeated stage, stale host source and unavailable renderer commit, preservation of the original canonical input.

## Native evidence

Windows x64, AMD Radeon RX 6900 XT, same 960x680 physical client area, same ordinary Blood counter and UIA tick witness. Both pristine .22 renderer binaries built in isolated workspaces; D3D11 source was changed only to print actual PCI adapter identity. D3D11 selected vendor 0x1002, device 0x73bf, WARP false.

| Metric | D3D12 | D3D11 |
|---|---:|---:|
| Live CPU, one core, ~12 s | 92.67% | 0.00% measurable |
| Paused CPU, one core, ~5 s | 96.23% | 0.00% measurable |
| Live private working set | 94.08 MiB | 22.09 MiB |
| Live RSS | 127.38 MiB | 44.86 MiB |
| Live private commit | 154.75 MiB | 45.43 MiB |

Each live run advanced 12 accepted UIA ticks; paused runs advanced zero. Both exited cleanly. D3D12 hottest non-window thread was `amdxc64.dll`. D3D11 CPU time did not advance at the measurement's resolution; this is not a claim of mathematically zero CPU.

The canonical composed overlay was independently compiled with the same pinned compiler, existing native Vein host/input fixture and an ordinary Kit-only window counter.

- Native receipt fixture SHA256 `023041d68101af8e18dee7898c0ef8deac31c80b330ea8edf256ed7c6f69ff9b`, exit 0.
- Kit counter fixture SHA256 `c018b5902b4986f5c555b110b25c858282832229890bf9f8b0b266d681ce1eea`, exit 0.
- Both original and launched copies rehashed to identical SHA256 before/after; native adapter reports RX 6900 XT, WARP false.

Real native receipt regression output:

```text
PRESENTED_1 serial=1 presented_ns=90398156250000 dgen=1 lgen=1 header_w=360.0 pixel_w=360
PRESENT_AUTHORITY_PENDING_OK
PRESENT_AUTHORITY_RECOVERY_OK
WIN_INPUT_PRODUCER_RACE_OK
RESIZED_2 serial=3 presented_ns=90398375000000 lgen=3 header_w=520.0 pixel_w=1040
INPUT_PARITY_3 serial=6 presented_ns=90398718750000 stamp_rev=6
RECOVERY_4 dgen_rec=2 dgen_fin=3 pt4=90399125000000 pt5=90399281250000 alloc=4 reclaimed=4 gpu_up=4 gpu_rel=4 warm_alloc=0
WIN_HOST_NATIVE_OK
```

The ordinary Kit counter accepted one actual native UIA button invocation, continued refreshing while visible-unfocused, retired refresh when hidden or minimized (zero ticks during each retirement probe), restored, and closed normally.

## Admission

GO for this **opt-in diagnostic profile**. No default renderer change, production claim, full product performance claim, physical-input/display qualification, other GPU-vendor qualification, strict native custody claim, or Blood 0.0.25 compatibility claim. The native fixture uses owned windows, posted events and UIA, not a person operating physical hardware.
