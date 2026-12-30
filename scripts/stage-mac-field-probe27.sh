#!/usr/bin/env bash
# Stage the 51 field controls in the caller's disposable workspace.
set -euo pipefail
members=${1:?expected Blood workspace members}
fixture=$(cd "$(dirname "$0")/../fixtures/blood27-mac-field-route" && pwd -P)
for patch in client clock range-client expiry-clock; do git apply "$fixture/$patch.patch"; done
mkdir probe
cp "$fixture/package.blood" probe/
cat "$fixture/edit_tests.blood" "$fixture/receipt-tests.inc" >probe/edit_tests.blood
git apply "$fixture/ordered-probe.patch"
cat "$fixture"/{ordered-tests,range-tests,range-ordered,unmark-bind-tests,expiry-tests,marked-range-tests}.inc >>probe/edit_tests.blood
echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
