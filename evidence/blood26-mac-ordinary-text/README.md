# Ordinary Mac Runner text regression

Base Vein commit `8226cc82380f1b55182397651370c97e5e8f9f0d`. Official .26 release archive and source tree hashes are in [test.txt](test.txt). The test was run with the exact portable and optional Mac host stages checked against their unchanged manifests.

One fresh native headless test execution passed, containing both 1× and 2× backing cases (300×150 / 600×300 pixels). The ordinary Runner measured 18pt narrow and wide text against native advances, painted a right-aligned 13pt cell, changed CJK pairs without altering the other label regions, and restored the blank frame byte for byte. No visible window or actual display receipt was required.

An initial fixture build was refused for an unsupported Vec method; correcting the fixture to use Blood's existing buffer API passed. The final strengthened fixture is independently reproducible with [mac-ordinary-text.sh](../../scripts/mac-ordinary-text.sh). No engine, renderer or patch code was changed. This is a Mac headless slice of #161/#174, not full acceptance. Windows/Linux, actual font provenance/coverage, fractional backing, IME and Tree-host receipt qualification remain separate.
