# Internal Wayland content owner: portable prerequisites, native pending

Exact source commit `118f748e638734dc96a1ee96ed4aa8bbad06dcaa`,
tree `c483f295933792e5dd2925ab338dd48ba261bda0`, parent
`485ebd1317765449d570fe97c0ec5dda1e5ffcc3`.

The existing fixture now consumes the internal owner; old
`evidence/linux-cpu-packet-125` is unchanged and belongs to its
earlier native source. No new native Wayland compilation/launch,
protocol feedback or physical qualification was attempted here.

Portable Mac C11, -Wall -Wextra -Werror (receipt and admission also
-pedantic):
```
RECEIPT_REDUCER_OK
WAYLAND_CONTENT_ADMISSION_OK slot_cases=64 identity_and_state=1
WAYLAND_CPU_PACKET_ORACLE_OK frames=2 pixels=1890 atomic_refusal=1
ALL_INVARIANTS_OK
```

The CPU oracle used the exact pinned Blood UI tree and shared #148
header, staged by the existing routine. Admission predicates are
actually used by the native owner; the 64-case release table is
not a native buffer-release witness. Python runner passes AST parse.
No default Linux shell, WGPU, Tree or host ABI changed, and no
product scene/physical claim is made. Independent review and a new
native compile+private Weston trace are needed before calling this
extraction native GO.

## Fresh WSL native fixture GO

Converged exact source `6b446bb092ea3792bc0456515b7f6bf04ab7f4ee`
tree `9cb9b80734a971d9204ff0b166df92aec9fe5730` on main
`1d253d76f118fe04c833c35c286a3c4219f8b8ac`; all reviewed owner,
fixture, runner and CPU source patch bytes unchanged. Exact Git
archive SHA-256
`da44f8260e36144f8e0dced9d286a9a9fa496b79f27d280d136ae5eac0a64901`
(43,192 bytes) verified before extraction on Windows and WSL,
pinned Blood UI tree verified. Sibling staging outside extracted
repo, Ubuntu clang 18.1.3, private Weston headless Pixman 640x480.

New native executable
`5f939653aaccccbc20adf28ae40891438a0e0cc65752d637fdbb75be0e831406`
passed all four modes in one bounded trace, exit 0:
- Two solid and two actual CPU packet commits: distinct feedback
  IDs 13/14 within each run, clock 4 (MONOTONIC_RAW), DISPLAYED
  receipt after commit, actual buffer releases; each CPU mapping
  checked before attach. Wrong-key admission, second prepare/
  submit and active-slot reclamation refused by the actual owner,
  and a minimum-size state-only commit interposed without
  assigning new content feedback (checks are fixture exit gates).
- No-feedback control remained UNKNOWN despite frame callback
  and release. Destroy control obtained genuine DROPPED and
  invalidated receipt, raw discarded 1 and release, no displayed.
- Pure receipt reducer, 64-case admission and 1890-pixel CPU oracle
  passed; Weston exited 0, private socket removed, owned process
  group gone. No host display accessed.

Exact numeric evidence files reproduced from the test output and
verified against original WSL hashes in SHA256SUMS. New build
metadata binds all ten owner/fixture sources, staged CPU headers
and protocol XML hashes. Historical previous fixture evidence
remains unchanged. Scope GO for reusable native module in the
private compositor fixture, not product Linux shell, terminal
hide/unmap, physical monitor, GPU or user input authority.
