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
