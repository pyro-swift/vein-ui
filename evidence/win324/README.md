# Windows list comparison #324

**BLOCKED foreground comparison.** The live process CPU interval starts at
checkpoint 3 immediately before the first update and ends at checkpoint 8
before scrolling, matching the Mac workload. Checkpoint 2 starts setup.

**Investigate on Radeon RX 6900 XT. Keep D3D12 as the reference.** The earlier
[1 Hz result](../win-d3d11-blood25/README.md) remains a hypothesis for the
[10k workload](../../fixtures/list320/README.md). No matched foreground trials
ran on 2027-01-01. The configured Windows machine had a disconnected user
session. Its inventory reported driver 32.0.21045.35002 and 60 Hz. That
inventory cannot establish presentation cadence, DPI or an active display.

## Observations

The two Windows builds of the ordinary #320 View linked with 110 objects each.
[Binary hashes and stock runs](stock.txt) identify stock324 (D3D12), exp324
(opt-in D3D11), hs324 (stock headless) and he324 (candidate headless).
The optional upstream GPUI and Rune stages passed offline Cargo manifest
checks only. Their Windows binaries, selected backends and adapters remain
unobserved.

[First WARP preflight](preflight.txt) and the subsequent stock runs exercised
D3D12 → D3D11 → D3D12 in fresh processes. Stock D3D12 has no adapter log.
[Adapter-logged repeat](adapters.txt) used diag324, a separate D3D12 build
with two diagnostic print sites. Rows give WARP request (0 or 1), round,
program and exit status. Each following line groups identical adapter reports.
Local scratch path prefixes were removed.

| Offscreen target | D3D12 before | D3D11 | D3D12 after | Verdict |
|---|---:|---:|---:|---|
| AMD 1002:73bf | 3/3 | 3/3 | 3/3 | Investigate visible parity |
| Software WARP | 3/3 | 3/3 | 3/3 | Keep as software control only |

Each zero exit checked 16 independently opened 1× offscreen surfaces with
the shared row builder, Arial registration, exact pixel dimensions, complete
BGRA readback, 24 pt keyed row positions and bounded dark pixel counts per
row. This checks that text-like pixels exist. It cannot identify individual
glyphs, prove a value change, or exercise continuity across frames. Returning
to the stock binary and restaging byte-identical stock UI sources tests
rollback. It does not simulate device loss.

No timing comparisons follow from these probes. Visible updates, selection,
idle and live CPU, private bytes, RSS, frame and input p95, hide/restore,
device recovery and stale actions after target recreation remain unknown
for all four programs. No exact display receipts exist for either renderer.
Neither a fence nor Present grants display authority. Historical
[D3D12 presentation evidence](../win-122-present-epoch-20261226/README.md)
and the [D3D11 submission boundary](../../docs/accepted-frame-observation-research.md)
are independent and cannot certify these programs. #41 and #142 retain
cost and renderer follow-up. #122 owns exact presentation, #126 owns
[native input authority](../win-input-authority/2026-12-26.md),
and #201 and #204 retain input, identity and overlay decisions. No change to
#20 physical D3D12 acceptance, production pins or defaults. Renderer
discrepancies belong in private reproduction notes.

## Reproduce

Use [the Windows runner](../../fixtures/win324/README.md). Both renderers
used Blood `5efea40fba346e8f81540ba851b9c5e12fbde042` and workload SHA-256
`6ad33d6c00ba4aeecebf3d1103fab82efccfac6762a56ca25551393b57d05dcc`.
Mac arm64 self-hosted stage 2 HEAD compiler (the Mac comparison used stage 1 from the same revision) SHA-256
`a17d56cad3c714015af1ce2c4980b1f4cca4c73ffb1abbe2d46e9716b952a40c`,
sealed sysroot.k2
`91503ee4ff42952ec98d2648fa2f4e9392cfdb465a423d021e7ae5d3c3365dfe`.
Target x86_64-pc-windows-msvc, emitted -O3 -march=x86-64-v3,
VS 2022 x64 environment 17.14.47, clang 23.1.7 and lld. IR manifests
carry the full flags. No cross-platform cost comparison.
