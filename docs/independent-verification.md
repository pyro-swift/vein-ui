# Independent engine verification

Build the engine using only this repository and the appropriate Blood pin.
The external component library owns its own application replay and design
policies. A change in component style or toolkit must not change engine
dependencies, test startup, or the host lifecycle.

## Reproduce the boundary

Use a clean clone with history so the RC-21 checksum check can read its
historical tree. No sibling consumer, prebuilt application or Kit environment
variable is needed. On arm64 macOS with Metal, use an absolute path to a
verified Blood 0.0.27 pin and a private TMPDIR outside the checkout.

```sh
bash scripts/check-invariants.sh
python3 fixtures/blood27-mac-field-route/test_overlap.py
python3 fixtures/blood27-mac-navigation/test_navigation.py
scripts/mac-field-space27.sh "$pin"
scripts/mac-field-candidate27.sh "$pin" --profiles
```

At 723227e the invariant check passed in a standalone clone. In that
disposable copy, adding the former external Kit variable to the serial
launcher caused the check to fail. Restoring the launcher restored the
clean tree. The check targets known imports, executables and entry points.
It cannot establish that an arbitrary new dependency is safe.

The two offline suites passed 18 and 9 tests. The independent Space probe
passed 63/63 cases on each of mac, mac-outline and mac-kit. The mac-kit
name identifies a locked Blood profile. It does not invoke another repository.

The field candidate exited with status 2 on the first sandboxed run after
staging mac-field. A fresh run with local Metal access passed on mac-field
and mac-outline-field. Each profile passed 51 synthetic Runner cases,
86 field tests, 2 shell tests and 4 host tests. Both scripts first verified
one VM and 48 native pristine cases. No foreground windows were used.

## Application replay handoff

The downstream launcher in Kit, `tools/e01/run-mac-onscreen-gates.sh`,
selects a frozen example and trace inputs from Git. Its build-only mode
reconstructed both ordinary and outline controls and candidates on macOS
arm64. The navigation typecheck verified all seven inputs from the
[recorded control manifest](../fixtures/blood27-mac-navigation/control.sha256)
and passed the synthetic AX readback tests. The application lock did not
change. Keep the historical [field](../evidence/blood27-mac-field-route/README.md)
and [navigation](../evidence/blood27-mac-navigation/README.md) records with
their original revisions. Use the [old launcher at c7d3144](https://github.com/pyro-swift/vein-ui/tree/c7d3144578cfc082a7abc2a6a0ce459be35faae2/scripts)
for exact historical commands.

These checks do not establish physical input, VoiceOver, or live E01
behavior. Keep the independent real-window refresh trial for Tab and
Shift-Tab separate from the downstream application qualification for
[#287](https://github.com/pyro-swift/vein-ui/issues/287) and
[#291](https://github.com/pyro-swift/vein-ui/issues/291).

## Standalone delivery branch

On the fd57f59 base both offline suites passed again (18 and 9 cases).
All four retired foreground switches returned usage status 2. Temporary
untracked files containing an external import, the old environment
variable and a sibling path were independently rejected in fixtures,
scripts and patches. The guard scans tracked and nonignored untracked
inputs. It excludes documentation, its own patterns and seven historical
patch, checksum and trace files listed in the script. Those records remain
for offline replay. No active launcher requires the recorded executable.
