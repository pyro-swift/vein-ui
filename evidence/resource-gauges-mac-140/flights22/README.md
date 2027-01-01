# Mac owner and portable ledger measurements

The [source commit](git.txt) and [manifest](sources.sha256) identify both
runs before the standalone replay checker was extracted. The comparison
uses synthetic labels and fixture-owned processes only.

* Run `scripts/resource-gauges.sh "$pin26"` for the [logical fixture](summary.json).
  The 14 portable tests passed. Each arm executed 100,000 cycles per
  trial. Median elapsed time rose from 37.742 to 38.978 ms with gauges
  enabled. Allocation counts and cumulative heap bytes matched.
* Run `scripts/run-mac-onscreen-gates.sh "$pin22" --gauges22` on an active
  Apple Silicon desktop. For offscreen only use
  `scripts/mac-resource-gauges.sh "$pin22"`. The [artifact hashes](native-artifacts.sha256)
  cover the native executable and staged renderer in that order.
* Replay the [native samples](native_gauge.txt) and negative cases with
  `python3 -B fixtures/resource-gauges/test_mac.py`.

The offscreen scene renders 12 frames per process-local trial at 1920 ×
1360 and 2×. Each enabled trial observed 12 submitted, 12 completed,
peak one and zero outstanding command buffers. Disabled counters stay
zero while the same scene renders. Completions count before the slot is
released. All three enabled owners reached the pre-free witness.
The [summary](native_summary.json) gives an elapsed median ratio of
0.964 across three pairs. This noisy measurement cannot establish a speedup.

The CPU window retained one backing during live and idle, released it
while hidden, acquired another on restore and closed with two acquisitions
and two retirements. Context and image spans can overlap. Do not add
them to one another or to process footprint. The offscreen workload is
unpaced and serial. It does not establish display latency, multi-window
concurrency, GPU residency or a production memory ceiling.
