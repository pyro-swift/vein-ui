# Development waves

Follow [ADR-0006](adr/0006-prefer-upstream-releases.md) and the
[toolchain guide](toolchains.md). The current comparison batch is frozen
at [Blood v0.0.30](../scripts/blood30.lock.json), a Candidate. Its
[stock layout refusal](../evidence/blood30/stock.log) leaves all Stable
pins unchanged. Historical experiments keep their original source SHAs.

| Wave | Dependency and acceptance |
|---|---|
| 0 | Sync the base and merge only reviewed, green changes. Keep drafts separate. |
| 1 | Engine verification must run without a sibling application, component library or design system. |
| 2 | Verify resizing, scale, pointer, keyboard and IME against the current displayed frame. Reject stale or unconfirmed input. |
| 3 | Check text pixels, idle CPU and memory on the qualified adapters. Require interactive latency and restoration evidence before changing idle behavior. |
| 4 | Exercise application workloads through public engine APIs. Downstream packages own their styles and integration. |
| 5 | Require per-platform physical hardware, endurance, accessibility, recovery and rollback evidence before release. |
| 6 | Keep distribution and system integration behind #21 and separate authorization. |

For #319, retain the historical [layout](../evidence/layout321/README.md),
[text](text-comparison.md), [Mac list](../evidence/list320/README.md) and [input](../evidence/input323/README.md)
results at their recorded revisions. Apply the [per-ticket comparison contract](adr/0006-prefer-upstream-releases.md#comparison-contract-for-319324)
to new batches. #324 still needs a matched foreground Windows desktop.
Offscreen tests cannot establish physical display timing.

Prioritize desktop behavior and fixes before exploratory work. Record
upstream rendering limitations privately and continue independent gates.

## Desktop integration evidence

- [Standalone verification](independent-verification.md) keeps application
  replay downstream. The serial launcher retains the Mac scale, text,
  list and input gates.
- [Mac zoom](../evidence/mac-scale-76/README.md), [Windows queue ordering](../evidence/win-input-authority/inbox.md)
  and [Linux scale and resize](linux-dpi-buffer-plan.md) cover distinct
  host paths. Keep monitor transitions and physical input open.
- [Native text readback](../fixtures/native-text/README.md) compares ink
  with aligned blank rows on all three platforms. The Windows default
  adapter remains unidentified. The strict Linux path records submission
  without a presentation timestamp.
- Retain the existing keyboard and IME refusal behavior until native input
  carries an editor and focus lifetime across buffered dispatch. Keep
  current idle defaults pending first-update and restore evidence.
