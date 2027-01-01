# Private build lifetime (#294)

A synchronous verification gate owns its private compiler, standard store,
object and package caches and compilation databases until its last command
finishes. The [exit handler](../../scripts/blood-build-root.sh) checks the
exact directory, owner, device and inode before releasing the private tree.
It refuses an unexpected replacement and leaves the original path alone.
Logs, staged sources, exported binaries, browser assets and replay inputs
remain in the printed evidence directory. Preserve that directory for any
consumer still using the handoff.

## Scope and replay

From the repository root, audit the callers with
`git grep -nE 'source .*prepare-(blood27|blood26-portable|mac-gate)' -- '*.sh'`.
The 36 matching files include the Mac dispatcher, 5 callers of that
dispatcher, 21 other .26 entry points and 9 other .27 entry points,
including the range probe under fixtures. The dispatcher selects .26 or .27.
The historical .25 portable helper has no tracked shell callers. Earlier
standalone platform gates with their own preparation are outside this test.
Do not redirect final binaries or manifests into the private build root.

Use an absolute private TMPDIR outside the checkout and verified pin
directories. These tests need no external component library.

```sh
scripts/test-blood-build-root.sh
scripts/test-blood-handoff27.sh "$pin27"
scripts/identity.sh "$pin26"
```

The first test checks success, status 42, cancellation, directory replacement,
a link to sibling data and TERM while a foreground consumer still needs the
directory. The refusal message in the replacement case is expected. The
second runs two full portable gates. After each gate exits, it checks the
five-file handoff manifest and reruns the exported collection benchmark.
The benchmark emits metrics on stderr, so the gate captures both streams.

## Historical measurements at c7d3144 plus the cleanup patch on Apple Silicon macOS

Sampled logical peak sums regular file sizes in the new private root every
250 ms plus scan time. This is a lower bound. Retained bytes count the
evidence tree after release, before adding the measurement harness's own
post-run checksum file. Free bytes come from disk usage on the task volume.
All figures are bytes.

| Trial | Sampled private peak | Private retained | Evidence retained | Free before | Free after |
| --- | ---: | ---: | ---: | ---: | ---: |
| .27 portable A | 1237008030 | 0 | 38884746 | 733452779520 | 733384007680 |
| .27 portable B | 1237980359 | 0 | 38885522 | 733384007680 | 732325904384 |
| .26 identity | 459450806 | 0 | 18828494 | 732299595776 | 732154839040 |

The two .27 trials passed the 1 VM, 48 native and 354 portable cases and
the expected compiler refusals. The released binaries each ran 100000 records
and 64 logical commits with 64 simulated presentations. A exposed an empty
stdout-only benchmark log. B captured stderr and added the pre-release
manifest. The .26 run passed 27 identity cases and the negative checks.
The user and temporary Blood cache allocations measured by du stayed at
5105868800 and 150253568 bytes respectively. The filesystem was shared with
other activity, including another qualification during B. Free-space deltas
cannot be attributed to a single gate.

An invalid .27 pin directory failed with status 1. TERM sent to the outer
.27 gate during extraction returned 143. Neither left a private build root.
No recovery is attempted for power loss, SIGKILL, detached consumers or an
unverified directory. Before manual recovery establish ownership from the
specific task and confirm all consumers have exited. A name or age alone is
insufficient. No shared cache, original release, or existing task is swept.

## Stable integration replay

On the d27e858 base with this cleanup, the five ownership and cancellation
cases passed. After `scripts/keyed-collection.sh "$pin26"` returned, its
source manifest verified, the 364 staged test executions in tests.txt had
passed and no .build.*, db or toolchain directory remained. Rerunning
`./collection-bench` in the evidence directory produced 64 logical commits
and 64 simulated presentations. The .27 measurements above remain historical.
