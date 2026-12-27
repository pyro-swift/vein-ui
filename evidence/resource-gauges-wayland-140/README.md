# #140 — portable actual mapping-boundary witness

Source `33d2c5450e8446db6f0f44a30f63fdc1fce03986`, tree
`6f030e3c89ae28aac6108a46ba569fc14808d147`, base
`b139d6b1fc260c88364016af5567ebeed9e0c182`. macOS arm64, Apple Clang
21.0.0 (`clang-2100.1.1.101`). No Blood build or native window. The initial
red fixture failed to compile before the accounting header existed. The
new portable gate compiles and invokes the same map/unmap helpers consumed
by the actual opt-in Wayland content owner, using private unlinked files.

Actual **six** successful mappings, including disabled diagnostic control
and failure-retention case, across independent owner fixtures, were
unmapped; a deliberate invalid-address unmap failed and the affected
ledger remained unavailable and unbalanced after cleanup. Deterministic
reducer cases also refused duplicate, stale owner/token, size mismatch,
slot/cumulative overflow, duplicate close and reacquire after close. The counts and measured
mapping lengths are not physical memory or GPU allocations. This is not a
performance benchmark.

Exact portable outcomes in [portable.txt](portable.txt):

| Built artifact | SHA256 | Outcome |
| --- | --- | --- |
| Optimized mapping fixture, C11 `-O2 -Wall -Wextra -Werror -pedantic` | `ad1739268cc936162b8b418a2ee818bdfba3d06668216f6ec1a34dd8a7810de0` | exit 0 |
| Mapping fixture, C11 `-O1 -fsanitize=address,undefined` and strict warnings | `086b925da41b11cfdbcce059f546efaa490de1b8aa6cb5bd6f3590311476bf1d` | exit 0, no sanitizer report |
| Existing receipt reducer, C11 strict warnings | `b585d317fc1d325d85a01088fe215e83b6083ab86b804244583234c8de39c0cb` | exit 0 |
| Existing content admission reducer, C11 strict warnings | `3aee4fe564548d67101cd51c4f1a30d7001e20da23fd25efab723427bc1ffa71` | exit 0, 64 slot cases |

Source manifest [sources.sha256](sources.sha256) digest
`4064775e70d31a9a79cd749420362b176d5735cb2d67feb688bf9e8182580175`;
portable receipt digest
`0e9782540eb63635a20e2f84c4d6e543af80579efc51417040d805f571018028`.
`scripts/check-invariants.sh` passed all seven checks, runner Python AST
parsed. No historical evidence manifests rewritten.

**GO for the scoped portable mapping accounting boundary only.** Actual
Wayland fixture compile, run and per-owner close witness for this exact
source are not claimed here (no Wayland development environment in the
selected portable Mac lane, no GUI/native compositor work undertaken).
The optional runner source is staged for a later authorized isolated
Linux `--mapping-gauge` run. Paired overhead, native scene/text/atlas,
other backing/buffer/GPU leases, physical or private process footprint,
actual idle/hidden/restored phases and full #140/#20 stay open. No new
rendering backend or production/default shell change.
