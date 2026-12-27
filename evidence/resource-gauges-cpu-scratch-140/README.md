# CPU packet linear scratch gauge (portable evidence)

Source commit `271e1948714ab4e3ea1e51307fe21da276415d28`, tree
`ce122084fd07a03ae6628b7d77d9bdfc1b1133a4`; independent of the Wayland
mapping ledger branch. Pinned Blood UI tree
`7111e3714d6d4dee768ee731dde412490493e1c9` at commit
`0d07ddcf89721ce27cff19f8a346029fc0f28937` was verified before staging
only the three CPU headers. The shared raster patch is unchanged.

On Darwin arm64, the actual private CPU packet path was compiled with
Clang C11 -O2 -Wall -Wextra -Werror and separately -O1 with
AddressSanitizer and UndefinedBehaviorSanitizer. Both exited zero.
The existing numeric oracle marker is retained for compatibility;
the exact tested source asserts independent per-owner scratch counts
and equal pixels, real allocations/frees, failed allocation injection,
stale, duplicate, foreign owner, wrong-size and overflow accounting,
and no false valid reset. The new test initially failed to compile
without the scratch ledger API. No native Windows or Linux compositor
run, native lifecycle or process memory claim. #140 remains open.
