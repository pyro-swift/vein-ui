#!/bin/bash
# A local, network-free replay gate against a release archive and its matching source checkout.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
if [[ $# != 1 ]]; then echo "usage: $0 <Blood-v0.0.26-directory>" >&2; exit 2; fi
source "$repo/scripts/prepare-blood26-portable.sh"
mkdir "$out/ws/fixtures"
cp -R "$repo/fixtures/identity" "$out/ws/fixtures/identity"
cp -R "$repo/engine" "$out/ws/engine"
cat > "$out/ws/workspace.blood" <<'WORKSPACE'
Workspace { members: ["pkg/ui", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/abi", "pkg/color", "pkg/gpu", "pkg/motion", "pkg/verify", "engine", "fixtures/identity"] }
WORKSPACE
cd "$out/ws"
"$blood" --db "$vein_build_root/db" test fixtures/identity/identity_tests.blood | tee "$out/tests.txt"
# Compile-negative files are staged one at a time so unrelated refusals cannot
# mask a bypass. Require the intended compiler refusal, never a runtime trap.
cp fixtures/identity/identity_tests.blood "$out/positive.blood"
for negative in fixtures/identity/negative/*.blood.txt; do
    name=$(basename "$negative" .blood.txt)
    case "$name" in
        node-cycle) expected=use_after_move ;;
        *-clone) expected=not_copyable ;;
        *-copy) expected=invalid_copy ;;
        tree-unclosed|permit-uncanceled) expected=linear_not_consumed ;;
        *) echo "Unknown negative: $name" >&2; exit 1 ;;
    esac
    cp "$negative" fixtures/identity/identity_tests.blood
    result=0
    "$blood" --db "$vein_build_root/db" test fixtures/identity/identity_tests.blood > "$out/$name.txt" 2>&1 || result=$?
    cat "$out/$name.txt"
    printf 'exit=%s\n' "$result" | tee -a "$out/$name.txt"
    [[ "$result" == 2 ]]
    grep -q "rejected $expected:" "$out/$name.txt"
    grep -q 'picked=1 executed=0 passed=0 failed=0 skipped=0 refused=1' "$out/$name.txt"
done
cp "$out/positive.blood" fixtures/identity/identity_tests.blood
shasum -a 256 engine/package.blood engine/identity.blood fixtures/identity/package.blood fixtures/identity/identity_tests.blood fixtures/identity/negative/*.blood.txt | tee "$out/sources.sha256"
(cd "$repo" && shasum -a 256 -c "$out/sources.sha256")
