# #161 — Windows compatibility frame text (portable/source qualification)

Base `95e346a000ba8cbe02388f988f66d50237d61b86`; exact source commit
`e0739e23cc9f0e8144e687e0b60bb830259b6f14`, tree
`2b1249d95cf75f157bcdfc40afadd12fdf11b3a6`. Independent review fix source
`1b87767c9681a93a2ab091e3fcc0f1a161d89457`, tree
`b4aaf474eeeffffbe15a589014941d98c023f0b0`.

The compatibility WinSession, DirectWrite, accessibility, headless and snapshot
routes now use the existing stamp-bound prepared-frame text resolver. A snapshot
after submit has consumed the prepared stamp, so it may reuse session-owned text
only for the same confirmed current displayed stamp and unchanged Window encode
serial, host/device/layer identity, with no pending receipt. Both snapshot paths
require a live native identity observation immediately before flush, not just the
cached generations; only an explicitly prepared headless target may have layer
zero. Unknown/changed identity refuses and invalidates the text cache. No native display
authority is produced by a snapshot; unknown and unbound payloads are refused.
Fresh prepared snapshots resolve the current packet. The cache is invalidated
on identity changes and discarded on adoption/recreate/recovery; receipt-free
headless calls refuse armed frames. Tree-backed screenshot fixtures check the
snapshot result before saving. Strict WinSession and the canonical Windows
patches/direct manually authored packets are unchanged.

Portable source qualification used an isolated copy of the pinned Blood UI
workspace and the existing verified Windows host/UIA patches (no modification
to the patches). Pinned Mac compiler and sysroot SHA-256:
`ebe937efe9b4639d2767c8978a81a69ca41f9a3b7ffab14624a953df24d551c4` and
`a3a0b3f0030d78f3f2c8b5f44d7ee8c0202586e443aa8e42e998e649ab2a5d48`.
The three cache/identity tests executed against an actual portable encoder, including
confirmed stamp/encode binding, a new encoded packet, malformed ranges, and
an actual CJK field preedit splice, and unknown/foreign/retired device/layer
identity negative predicates with a distinct prepared headless layer-zero lane. The shared resolver's existing CJK and
range/foreign-stamp tests independently passed in the isolated Mac staging
copy. Targeted source typecheck covered 12 compatibility/adoption/recovery
entry points; the initial workspace test setup had an unrelated missing
fixture dependency and was corrected by using separate Windows and Mac
staging workspaces. No desktop/native window or Windows executable was
launched; the screenshot fixture changes are source-only.

Partial qualification only. Windows native text pixels, DirectWrite rendering,
physical IME/UIA, strict host, and actual screenshot readback remain unqualified.
Issue #161 remains open.
