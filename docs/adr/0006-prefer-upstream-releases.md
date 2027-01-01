# Prefer official upstream releases

Accepted 2027-01-01. This supersedes the rolling dev HEAD policy for
new batches. Finish an in-flight experiment on its original commit and
archive it as Experimental. Preserve its provenance.

| Lane | Selection and use |
| --- | --- |
| Stable | Daily work, CI and shipping use the fixed release already qualified for that target. Keep portable Blood 0.0.26 and each [native pin](../toolchains.md) until individually promoted. |
| Candidate | At batch start verify the latest official non-draft, non-prerelease version and resolve the tag to a full source commit. Exercise migration in isolation. Blood [v0.0.30](https://github.com/anomalyco/blood/releases/tag/v0.0.30) is the current candidate. |
| Experimental | Use a fixed development commit only for forward-looking checks and bug reproduction. The [2843736 compiler](../../evidence/blood-head/pin.txt) reports 0.0.30 but its source differs from release c28f090. |

Freeze version, full source commit, archive SHA-256 and dependency locks
for the entire batch. Verify bytes before use. Record generated binary
digests, patches, host and test inputs alongside results. No floating
branches or mid-batch upgrades. If a project has no official release,
document why a reviewed immutable commit is a suitable reference and
record its provenance. Recheck release availability at the next batch.

Promote separately per platform after a clean build, consumer replay,
behavior and performance checks for that platform, and a verified
rollback to the previous Stable toolchain. Preserve baseline receipts,
failure logs and unsupported cases. A successful portable run cannot
qualify a native host. Keep pkg/ui rendering defects in the private
ledger and continue independent work.

## Comparison contract for #319–324

Use the [batch lock](../../scripts/blood30.lock.json) for new comparisons.
Freeze the same workload, inputs, environment and observation interval
across participants. Rebuild each reference with its own locked dependencies
and record its artifact digest before scoring. A changed reference starts
a new series. Preserve the original scripts and results for historical replay.

- GPUI v0.3.0 uses its release tag and upstream Cargo.lock. GPUI Kit
  v1.2.0 is reading material only. No Kit dependency, sibling checkout
  or second production runtime is required.
- The offline GPUI consistency check uses Taffy exactly =0.16.1 and
  [the fixture lock](../../fixtures/layout321/Cargo.lock).
- Rune had no published release at verification. Retain the immutable
  anomalyco/rune revision already exercised in [#321](../../evidence/layout321/README.md)
  and [#323](../../evidence/input323/README.md) with its upstream Cargo.lock.

| Ticket | Required comparison |
| --- | --- |
| #319 | Keep per-case reuse, adaptation, retention or unsupported decisions and separate Stable, Candidate and Experimental evidence. |
| #320 | Match the 10k Mac workload, CPU interval, scroll and idle trace. |
| #321 | Keep layout breakpoints, picked identities and the offline controls. Report missing APIs explicitly. |
| #322 | Match font bytes, face, sizes and widths. Separate measurement, shaping and ink. |
| #323 | Match refresh cadence and input sequence. Check callbacks and independently observed focus and value. |
| #324 | Repeat the 10k workload on a connected Windows desktop with matched GPU, driver, DPI and display for both D3D paths and both references. Offscreen runs cannot establish presentation. |
