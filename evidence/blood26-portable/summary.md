# Blood 0.0.26 portable migration

Source: `5e39bf1df33b6f948a10ad29dc8060682bf0233d`, pkg/ui tree `b3426c1b1eb57aec47bd85e4e2729298e14d70dd`.
Linux x86-64 release archive SHA-256 `48d8559540831112ae35d5699db990eec5176566eee8e3ac29505fd34e62c1e6`;
compiler `f6f1c44da629d35f7fc79dfb3fe16bbc4ed8aaeaba0877659229b579e2413f40`, sysroot `20cb6ff2bc0701e208424acc598615955917a9f5d0e2bec102db88945e90a587`. WSL x86-64, clang-20.

Fresh local replay (no verdict reuse):

- `scripts/identity.sh <pin>`: 27/27 + seven intended compile refusals.
- `scripts/keyed-collection.sh <pin>`: pristine upstream 46/46; 349/349 across 17 staged engine/upstream suites, three intended collection compile refusals, 100,000-row benchmark exit 0 (peak RSS 22,147,072 bytes). Identity's 27 tests also occur in this suite, not an additional unique 27.
- Stock Style 456 bytes; staged Style 488 bytes, same 32-byte interned style increment as v0.0.25. The exact test-only patch does not weaken the stock ABI check.
- Resource lifetime scratch: 13/13 existing portable tests, omitting exactly one native MacResourceBridge test and its native helpers; fixture text selection type renamed to ui.doc.Selection. Native resource lifecycle is not established by this check.
- Independent Kit provisional consumer suite: 21/21.
- Static invariants: 7/7.

The upstream v0.0.26 Style definitions moved into style.blood. The staged layout remains bounded, typed composite semantics retain relationship pruning, and input-mask naming and fixed-point text dimensions follow the new ABI. Nested wheel residual follows the prior Vein contract while retaining upstream edge/rounding guards. No renderer selection, native input authority or CPU diagnostics are promoted here. Native qualification remains separate.
