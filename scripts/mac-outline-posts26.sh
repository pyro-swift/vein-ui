#!/usr/bin/env bash
# Launch only via run-mac-onscreen-gates.sh.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $(uname -sm) == 'Darwin arm64' && ( $# == 1 || ( $# == 2 && $2 == --blood27 ) ) ]] || exit 2
if [[ ${2:-} == --blood27 ]]; then
    source "$repo/scripts/prepare-blood27.sh" "$1"
    fixture="$repo/fixtures/blood26-mac-hierarchy"
    blood27_workspace "$out/ws" mac-active-trace
    blood27_workspace "$out/plain" mac-outline
else
    source "$repo/scripts/prepare-blood26-portable.sh" "$1"
    fixture="$repo/fixtures/blood26-mac-hierarchy"
    stage="$repo/scripts/stage-blood26-mac-outline-posts.sh"
    mkdir "$out/stock" "$out/plain" "$out/no-active"
    cp -R "$out/ws/pkg" "$out/plain/"
    git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
    cd "$out/ws"
    "$repo/scripts/stage-blood26-mac-host.sh" "$PWD" --accepted-frame-trace >"$out/mac-stage.txt"
    "$repo/scripts/stage-blood26-mac-hierarchy.sh" "$PWD" >>"$out/mac-stage.txt"
    cp -R pkg "$out/no-active/"
    if "$stage" "$out/no-active" >"$out/no-active.log" 2>&1; then exit 1; fi
    grep -Fq 'pkg/ui/a11y.blood: FAILED' "$out/no-active.log"
    "$repo/scripts/stage-blood26-mac-active.sh" "$PWD" >>"$out/mac-stage.txt"
fi
ctest=(xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -fsyntax-only)
"${ctest[@]}" -I"$fixture" "$fixture/posts/observer.m"
for profile in stock active posts; do
    metadata=outline
    case "$profile" in
        stock) cd "$out/stock"; metadata=stock ;;
        active) cd "$out/ws" ;;
        posts)
            if [[ ${2:-} == --blood27 ]]; then
                python3 "$repo/scripts/stage-blood27.py" "$PWD" mac-outline-trace --from mac-active-trace
            else
                "$stage" "$PWD" >>"$out/mac-stage.txt"
            fi ;;
    esac
    "$repo/scripts/stage-mac-hierarchy26-sample.sh" "$fixture/posts" "$metadata"
    adapter=pkg/ui/mac/a11y_mac.m
    cp "$adapter" "$out/$profile.m"
    for suffix in -plain ''; do
        lane="$profile$suffix"
        if [[ -z $suffix ]]; then
            cat "$fixture/posts/trace.h" "$out/$profile.m" >"$adapter"
        fi
        "${ctest[@]}" "$adapter"
        "$blood" --db "$out/$lane-db" build hierarchy.main -o "$out/$lane-probe"
    done
    cp "$out/$profile.m" "$adapter"
done
for lane in stock-plain stock active-plain active posts-plain posts; do
    VEIN_TRACE_ACCEPTED_FRAME=1 "$out/$lane-probe" 2>&1 | tee "$out/$lane.log"
done
python3 "$fixture/posts/check.py" "$out"

# The untraced stage must keep the existing direct and keyboard-owner controls.
cd "$out/plain"
if [[ ${2:-} != --blood27 ]]; then
    for part in host hierarchy active outline-posts; do
        "$repo/scripts/stage-blood26-mac-$part.sh" "$PWD" >>"$out/plain-stage.txt"
    done
fi
for profile in active direct; do
    sample="$fixture"
    if [[ $profile == active ]]; then sample="$fixture/active"; fi
    "$repo/scripts/stage-mac-hierarchy26-sample.sh" "$sample" outline
    "$blood" --db "$out/posts-$profile-db" build hierarchy.main -o "$out/posts-$profile-probe"
    if [[ $profile == active ]]; then
        "$blood" --db "$out/posts-$profile-db" test pkg/ui/a11y_tests.blood | tee "$out/a11y-tests.log"
    fi
    "$out/posts-$profile-probe" 2>&1 | tee "$out/posts-$profile.log"
done
