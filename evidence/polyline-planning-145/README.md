# Bounded polyline planning (#145) - portable scope

Tested source `07fa165ce03e8601eb12f5652dd79fc1d4d337ea`, tree
`c14fa77f90aa6ae397c487ca0f6d07c4bdc9cb06`, parent
`d86757d0ef926ac048c4759ab3e37a1c3fa68ac6`. Mac ARM64, pinned Blood
v0.0.22 executable SHA-256
`ebe937efe9b4639d2767c8978a81a69ca41f9a3b7ffab14624a953df24d551c4`,
std-store index
`a3a0b3f0030d78f3f2c8b5f44d7ee8c0202586e443aa8e42e998e649ab2a5d48`.
Copied the previously verified pinned Blood source stage (upstream
`0d07ddcf89721ce27cff19f8a346029fc0f28937`) and staged the exact current
Vein engine and tests into a fresh workspace. The five portable patch
files were verified byte-identical to that prior stage. No native window,
GPU or physical device test; fresh verdict cache disabled.

- Red test compilation refused (missing polyline type/function); log retained.
- Final new tests 4/4, legacy spatial-paint tests 3/3; zero refused/skipped.
- 21x60 point slots with 64 legacy strokes: 1,239 added edges, 1,303 total,
  83,392-byte packet cost. Plan is bounded; generic Tree rejects before
  revision or prepared stamp changes. At full 24x64 plus legacy512:
  1,512 added, 2,024 total / 129,536 bytes; malformed later path rejects all.
- Small projected runs preserve every adjacent pair and gap, and actual
  retained legacy Canvas stroke fields match manual lines under ancestor
  clip and declared scale 1/1.25/2, with zero canvas drops. These are
  portable logical stroke fields, not native pixels/AA or performance.
- Invariant checker: ALL_INVARIANTS_OK; exact source manifest retained.

Scoped GO for portable bounded geometry/cost and strict legacy refusal.
No capability to admit >512 into a generic Tree, no change to default
legacy Canvas or canonical Windows CPU patch. Full 16-core native chart
requires an attested compatible host admission and real pixel/resource
budget witness; #145 remains open.
