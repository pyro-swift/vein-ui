# Combined Wayland client backing and CPU scratch gauges (source-only)

Source `1b56f1f2b4827f1e14a2830ad5afd5daff0ad222`, tree
`3cf0f6e959bddb8413997f04f4847acc17ac479b`, exact main parent
`bf42ba129e84393b57d3f608fd688d3c7ac726d7`.
The native fixture's existing opt-in mapping mode now instruments the
CPU packet scratch before submission using the existing actual allocator
and ownership helpers. A stable owner witness is captured before close
because the content-owner close clears the owner struct. Scratch peak
is one frame, mapped peak is retained client backing; neither measures
OS memory residency, and neither is added to logical/GPU/process totals.

Portable scripts ran on arm64 Darwin. Both actual shared allocator
boundary tests exited zero; pure Python numeric receipt tests 2/2
passed, including false balance, wrong owner, wrong peak, missing
receipt and malformed field rejection. Source manifest records exact
native and portable inputs. No Linux compositor/native fixture compile
or run, display, GUI, OS process census, or physical memory claim.
Native Linux compilation requires Wayland development headers unavailable
on this host. #140 remains open; approved isolated native phase evidence
is still required.
