# #172 portable node typography

Source candidate: 1a27323b6ff158673976e54d4a7889b778bbeb72
tree 23a5ce037535d256c4da6171227a434d040330f7,
base 041ab6e9af5405e2d45c8f032647b182b8154c2b.

Blood v0.0.22 ARM64 compiler SHA-256
ebe937efe9b4639d2767c8978a81a69ca41f9a3b7ffab14624a953df24d551c4;
std-store sysroot SHA-256
a3a0b3f0030d78f3f2c8b5f44d7ee8c0202586e443aa8e42e998e649ab2a5d48.
Existing verified staged Blood UI source 0d07ddcf89721ce27cff19f8a346029fc0f28937,
UI tree 7111e3714d6d4dee768ee731dde412490493e1c9. Tests used a private
copy of the portable stage with fresh isolated DB and
BLOOD_NO_VERDICT_CACHE=1. Initial missing NodeTypography load rejection in
red.txt, then 25/25 environment, 22/22 identity and 5/5 presentation passes.
All seven check-invariants checks passed before evidence packaging.

The test inspects actual portable encoded TextRun sizes, faces and alignment
at each combination of three font scales and three backing scales.
The fixed/Hug fixture uses deterministic OutlineText; no native width,
physical presentation, CPU host budgets, or glyph appearance was measured.
