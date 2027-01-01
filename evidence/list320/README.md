# Mac list replay, #320 under #319

2027-01-01, Apple M5 Max, arm64 macOS 26.5.2 (25F84). [Replay commands and workload](../../fixtures/list320/README.md). This diagnostic complements #20, #140, #141 and #144. It does not qualify a release, the 100k framework exam or any Windows renderer.

## Provenance

| Program | Clean checkout | Build | Binary SHA-256 |
|---|---|---|---|
| Blood View | `5efea40fba346e8f81540ba851b9c5e12fbde042` | native default build, unpatched ui.Window.run_with | `0ef6e0097e0c7cf239ebc1d302c9944a104ecdb1a596a37c2ea0a6a64a284831` |
| Rune | `a9c429fe8c2e4815d49437b196edeb5909c634c6` | release, flat-core, direct-metal, text-system-core | `ccdbc09dc532e0f043cb4ed086c905417b4ad33fa95d4b68322b4e6efd0993ab` |
| Upstream GPUI | `17109f07a5a7f75b484de73404341b40497c957a` | release, runtime_shaders, font-kit | `61bc68457402701b889dd657ee707c365cd14cd3279e5dd9cf063b869c831b28` |

The HEAD compiler was bootstrapped with the official Mac arm64 v0.0.30 seed. Compiler SHA-256 `77c3289bdf54ad80005d02c73272d5be16039f1412893b8c95577f49a29335e7`, sealed std-store/sysroot.k2 SHA-256 `07fde755f249732634528ec0cc49b93d4dc19f38b8c54cb4377ffdaa6dffeba8`. The independent Blood workspace excluded ui/kit and examples and contained neither Rust checkout. No production pin changed. Rust 1.100.1, Cargo 1.100.1, Apple clang 21.0.0, ImageMagick 7.1.2-38.

## Visible work

Digest `6ad33d6c00ba4aeecebf3d1103fab82efccfac6762a56ca25551393b57d05dcc`. All clients requested Arial regular 14 on a 2× screen with a reported 120 Hz maximum. CAMetalLayer device inspection identified Apple M5 Max in each application. Actual variable display cadence, resolved per-glyph font, frame interval p95 and input-to-visible p95 are unavailable. No exact presentation receipt is inferred from the screenshots. Physical input and display authority remain with #20.

Review the first-round window crops for [Blood](list320-blood.png), [Rune](list320-rune.png) and [GPUI](list320-gpui.png). Read left to right across each strip. The first strip shows rows 1–20 with row 3 selected and values 0 through 5. The second shows offsets 24, 240, 2400, 24000, 120000 and 239400. Visible endpoints were 2–21, 11–30, 101–120, 1001–1020, 5001–5020 and 9976–9995. The last strip shows 9976–10000 at 640×600, then 9976–9995 at 720×480. The last four views show 9981–10000 at offset 239520 before selection, after selection, after restore and at end. The marker moved to 9999 and survived restore. No visible marker can establish selection while the original row is outside the viewport. The three hidden windows have no capture by design in each round.

[Preflight records](preflight.txt) retain unsuccessful and exploratory attempts. The first three batches were reference-only while the compiler was being prepared. Process-targeted posts, window activation, hide settling, frame sizing and a title-bar hit were reasons to discard entire batches. Codes 7, 9 and 10 indicate foreground, hide and post-action geometry/activation failures. The last preflight contained successful reference traces alongside failures. None contributes to the final sample. The Python negative control drops update 3 and requires rejection at checkpoint 5 even with an unchanged final state.

## Resource observations

[Raw records](record.txt) group by trial and include metadata, two private memory samples, 21 observer samples and client RGB SHA-256 hashes. Sample columns are zero-based checkpoint, action, actual seconds, combined user and system CPU ticks, physical footprint bytes, RSS bytes, client width, client height and active flag. CPU and memory precede the action. Window state follows it. The hashes follow the samples and omit the hidden checkpoint. Round order was Blood/Rune/GPUI, Rune/GPUI/Blood, GPUI/Blood/Rune.

**PARTIAL CPU attribution.** All CPU percentages are process totals. Single-core CPU percent uses elapsed seconds and Mach ticks × 125/3 ns. Idle spans checkpoints 1–2 and live spans 3–8, immediately before the first update through immediately before scrolling. Private memory is the sum of VM_REGION_TOP_INFO private_pages_resident × page size in the observed process, requested at checkpoints 2 and 8. RSS is the independent proc_pid_rusage value there. The test driver contributes to process CPU. Sampling and window capture overhead outside the process is excluded. Footprint is a separate OS ledger. Driver and application CPU cannot be split further here.

For the observed negative control, I replaced the checkpoint 5 image hash with checkpoint 4 in a copy of each first-round image sequence. The unchanged client check rejected all three at checkpoint 5. No raw files changed. The first two exploratory batches used targeted event posts, the third switched to a linked driver, and the last used a common timing delay for hide and restore. Final builds used a common 96-point inset, regular weight, content-size verification and private resident sampling.

|Trial|Idle process CPU %|Live process CPU %|Idle private MiB|Live private MiB|Idle RSS MiB|Live RSS MiB|
|---|---:|---:|---:|---:|---:|---:|
|0-blood|0.600|0.789|19.47|19.97|89.48|90.11|
|0-gpui|0.009|0.364|17.78|17.95|73.06|73.33|
|0-rune|0.021|0.251|16.36|16.45|86.28|86.39|
|1-blood|0.503|0.669|19.39|19.67|89.42|89.84|
|1-gpui|0.008|0.690|17.56|17.80|72.84|73.17|
|1-rune|0.015|0.357|16.11|16.19|86.03|86.12|
|2-blood|0.645|1.057|19.36|19.83|89.38|89.97|
|2-gpui|0.011|0.239|17.78|17.84|73.17|73.33|
|2-rune|0.012|0.183|16.14|16.20|86.06|86.14|

All nine final captures passed the serial gate. Each program reproduced its own 20 visible checkpoint hashes in all three rounds. Cross-program comparison used the labels and endpoints above. The same font request cannot establish identical rasterization.

**Verdict — retain the existing production path and investigate idle wakeups under #141.** Blood consumed 0.503–0.645% of one core at idle versus 0.008–0.021% in the controls. This small sample justifies tracing the standard loop's 16 ms polling configuration and host wake sources. It does not isolate a cause. Use #140 for memory attribution and #144 for independent row, focus and scroll checks. The comparison provides no basis for changing a renderer, pin or host qualification.
