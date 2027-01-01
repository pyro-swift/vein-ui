#!/usr/bin/env bash
# Opt-in portable and native offscreen qualification. No foreground windows.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 || ( $# == 2 && ( $2 == --web || $2 == --focus || ( $2 == --mac && $(uname -sm) == 'Darwin arm64' ) ) ) ]] ||
    { echo "usage: $0 <Blood-0.0.27-pin> [--mac|--web|--focus]" >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
if [[ ${2:-} == --focus ]]; then
    for profile in portable mac-field web-hover web-font-hover; do
        ws="$out/$profile"
        blood27_workspace "$ws" "$profile"
        python3 "$repo/scripts/stage-blood27.py" "$ws" "$profile-focus" --from "$profile"
        cd "$ws"
        cp "$repo/fixtures/blood27-focus-fill/fill_tests.blood" pkg/ui/
        "$blood" --db "$vein_build_root/$profile-db" test pkg/ui/{fill,focus_visible}_tests.blood --engine native \
            --show-output --timeout 60 | tee "$out/$profile.log"
        grep -Fq 'executed=14 passed=14 failed=0 skipped=0 refused=0' "$out/$profile.log"
    done
    exit 0
fi
if [[ ${2:-} == --web ]]; then
    for profile in stock web-measured web web-font web-hover web-font-hover; do
        if [[ $profile != stock ]]; then blood27_workspace "$out/$profile" "$profile"; fi
        echo "Web profile $profile"
        git --no-replace-objects -C "$pin/source" archive "$source" tools/ui-preview | tar -xf - -C "$out/$profile"
        cd "$out/$profile/pkg/ui/web/js"
        node abi_check.js
        node window_render_test.js
        node window_trap_test.js
        if [[ $profile != stock ]]; then
            node "$repo/fixtures/web-measured-text26/bridge-test.mjs" "$out/$profile"
        fi
        if [[ $profile == web-font* ]]; then
            node "$repo/fixtures/font-roles26/extent-test.mjs" "$out/$profile"
        fi
    done
    exit 0
fi
if [[ ${2:-} == --mac ]]; then
    blood27_workspace "$out/mac-kit" mac-kit
    for profile in stock mac-kit; do
        echo "Offscreen profile $profile"
        cd "$out/$profile"
        cp -R "$repo/fixtures/blood26-key-queue" queue
        cp "$repo/fixtures/blood26-ordinary-resize/resize_tests.blood" pkg/ui/app/vein_resize_tests.blood
        echo "Workspace { members:[$members,\"queue\"] }" >workspace.blood
        files=(queue/ pkg/ui/app/vein_resize_tests.blood)
        expected=7
        if [[ $profile == mac-kit ]]; then
            sed '/^priv fn turn(/,$s/{ ui.WindowHost }/{ ui.WindowHost, ui.MacReceiptHost }/g' \
                "$repo/fixtures/blood26-key-queue/queue_tests.blood" >queue/queue_tests.blood
            sed 's/{ui.WindowHost}/{ui.WindowHost, ui.MacReceiptHost}/g' \
                "$repo/fixtures/blood26-ordinary-resize/resize_tests.blood" >pkg/ui/app/vein_resize_tests.blood
            cp "$repo/fixtures/blood26-mac-receipts/field_route_tests.blood" pkg/ui/app/
            cp "$repo/fixtures/blood26-ordinary-text/text_tests.blood" pkg/ui/app/vein_text_tests.blood
            cp "$repo/fixtures/controlled-hover26/controlled_wheel_repick_tests.blood" pkg/ui/routing/
            files+=(pkg/ui/app/{field_route,vein_text}_tests.blood pkg/ui/routing/controlled_wheel_repick_tests.blood)
            expected=14
        fi
        "$blood" --db "$vein_build_root/$profile-db" test "${files[@]}" --engine native --show-output --timeout 60 | tee "$out/$profile.log"
        grep -Fq "executed=$expected passed=$expected failed=0 skipped=0 refused=0" "$out/$profile.log"
    done
    exit 0
fi
"$repo/scripts/test-stage-blood27.sh" "$out/stock"
blood27_workspace "$out/ws" portable-tests
cd "$out/ws"
cp -R "$repo/engine" .
mkdir fixtures
cp -R "$repo/fixtures"/{identity,constraint-flow,anchored-overlays,composite-semantics,responsive-grid,keyed-collection,environment,resource-gauges} fixtures/
echo 'Workspace { members: ['"$members"',"engine","fixtures/identity","fixtures/constraint-flow","fixtures/anchored-overlays","fixtures/composite-semantics","fixtures/responsive-grid","fixtures/keyed-collection","fixtures/environment","fixtures/resource-gauges"] }' >workspace.blood
"$blood" --db "$vein_build_root/db" test fixtures/ pkg/ui/kit/{overlays,tabs}_tests.blood \
    pkg/ui/{slab_layout,slab/memo_layout,a11y,gpu_abi,phase0_contract,slab}_tests.blood | tee "$out/portable.log"
grep -Fq 'executed=354 passed=354 failed=0 skipped=0 refused=0' "$out/portable.log"
for negative in fixtures/{identity,keyed-collection}/negative/*.blood.txt; do
    name=$(basename "$negative" .blood.txt)
    case "$name" in
        node-cycle) expected=use_after_move ;;
        *-clone) expected=not_copyable ;;
        *-copy) expected=invalid_copy ;;
        *-unclosed|permit-uncanceled) expected=linear_not_consumed ;;
        *) echo "Unknown negative $negative" >&2; exit 1 ;;
    esac
    case "$negative" in
        fixtures/identity/*) testfile=fixtures/identity/identity_tests.blood ;;
        *) testfile=fixtures/keyed-collection/collection_tests.blood ;;
    esac
    cp "$negative" "$testfile"
    status=0
    "$blood" --db "$vein_build_root/db" test "$testfile" > "$out/$name.log" 2>&1 || status=$?
    cp "$repo/$testfile" "$testfile"
    [[ $status == 2 ]]
    grep -F "rejected $expected:" "$out/$name.log"
    grep -Fq 'picked=1 executed=0 passed=0 failed=0 skipped=0 refused=1' "$out/$name.log"
done
"$blood" --db "$vein_build_root/db" build vein_keyed_collection.main -o "$out/collection"
"$out/collection" 2>&1 | tee "$out/collection.log"
grep -Fq 'logical_commits=64 fake_presented=64' "$out/collection.log"
(cd "$out" && shasum -a 256 pin.txt pristine.log portable.log collection collection.log > handoff.sha256)
