#!/usr/bin/env bash
# Exercise the native inbox with no visible window or physical keyboard.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || exit 2
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
mkdir "$out/stock"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
"$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" | tee "$out/mac-stage.txt"
for profile in stock ws; do
    cd "$out/$profile"
    echo "Profile $profile"
    echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","sample"] }' >workspace.blood
    mkdir sample
    cp "$repo/fixtures/blood26-key-queue/"*.blood sample/
    if [[ $profile == ws ]]; then
        # The optional Mac receipt stage adds this effect to Runner.next.
        sed '/^priv fn turn(/,$s/{ ui.WindowHost }/{ ui.WindowHost, ui.MacReceiptHost }/g' \
            "$repo/fixtures/blood26-key-queue/queue_tests.blood" >sample/queue_tests.blood
    fi
    "$blood" --db "$vein_build_root/$profile-db" test sample/ --engine native --timeout 30 --show-output | tee "$out/$profile.log"
done

# post_event has no timestamp parameter. Repeat only the batch in fresh copies
# with the producer clock fixed, preserving both original profiles for audit.
for profile in stock ws; do
    cd "$out/$profile"
    tied="$out/$profile-tied"
    mkdir "$tied"
    cp -R pkg sample workspace.blood "$tied/"
    shell=pkg/ui/mac/shell_mac.m
    sed '/^uint64_t blood_ui_post_event(/,/^}/s/\.t_ns = shell_now_ns(s)/.t_ns = 10000000uLL/' \
        "$shell" >"$tied/$shell"
    cd "$tied"
    [[ $(grep -Fc '.t_ns = 10000000uLL' "$shell") == 1 ]]
    echo "Profile $profile, fixed post time"
    "$blood" --db "$vein_build_root/$profile-tied-db" test 'key_queue.Runner consumes two queued Downs in one turn and never replays them on blur' \
        --engine native --timeout 30 --show-output | tee "$tied.log"
    grep -Fq 'batch actions=2 first=10000000 last=10000000' "$tied.log"
done
