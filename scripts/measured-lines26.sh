#!/usr/bin/env bash
# Portable line admission plus opt-in native measurement and encoded ink.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
if [[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]]; then
    native=mac
elif [[ $# == 2 && $2 == --linux && $(uname -sm) == 'Linux x86_64' ]]; then
    native=linux
elif [[ $# == 2 && $2 == --portable ]]; then
    native=false
else
    echo "usage: $0 <Blood-v0.0.26-directory> [--portable|--linux]" >&2
    exit 2
fi
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
cd "$out/ws"
cp -R "$repo/engine" "$repo/window_lines" .
mkdir sample
cp "$repo/fixtures/environment/"{package,environment_tests}.blood sample/
sed -i.bak 's/Dep { name: "vein_ui_engine" }/Dep { name: "vein_ui_engine" }, Dep { name: "vein_window_lines" }/' sample/package.blood
echo 'Workspace { members:["pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","engine","window_lines","sample"] }' >workspace.blood
"$blood" --db "$vein_build_root/db" test sample/environment_tests.blood | tee "$out/portable.log"
grep -Eq 'executed=[1-9][0-9]* passed=[1-9][0-9]* failed=0 skipped=0 refused=0' "$out/portable.log"
if [[ $native != false ]]; then
    if [[ $native == mac ]]; then
        "$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" | tee "$out/mac-stage.txt"
        "$repo/scripts/stage-blood26-mac-variable-font.sh" "$out/ws" | tee "$out/font-stage.txt"
    fi
    cp "$repo/fixtures/font-roles26/tree_tests.blood" sample/
    cp "$repo/fixtures/font-roles26/fonts/"{*.ttf,*-LICENSE.txt,SHA256SUMS} .
    shasum -a 256 -c SHA256SUMS
    if [[ $native == linux ]]; then
        unset WAYLAND_DISPLAY DISPLAY
        export XDG_RUNTIME_DIR="$out/runtime"
        mkdir -m 700 "$XDG_RUNTIME_DIR"
        read -r -a flags <<< "$(pkg-config --cflags --libs freetype2 harfbuzz fontconfig)"
        pkg-config --modversion freetype2 harfbuzz fontconfig >"$out/versions.txt"
        shasum -a 256 "$repo/fixtures/font-roles26/linux/"*.c >"$out/probes.sha256"
        for phase in stock candidate; do
            if [[ $phase == candidate ]]; then
                "$repo/scripts/stage-blood26-linux-variable-font.sh" "$out/ws" | tee "$out/font-stage.txt"
            fi
            "$BLOOD_CC" -std=c23 -Wall -Wextra -Wshadow -Werror -I pkg/ui/linux \
                "$repo/fixtures/font-roles26/linux/"{roles,paint}.c -lwgpu_native "${flags[@]}" -lm -lpthread \
                -o "$out/$phase"
            (cd "$out" && shasum -a 256 "$phase") >>"$out/probes.sha256"
            "$out/$phase" "$phase" >"$out/$phase.tsv" 2>"$out/$phase.log"
            cat "$out/$phase.log"
            [[ $(wc -l <"$out/$phase.tsv") == 217 ]]
        done
    fi
    "$blood" --db "$vein_build_root/native-db" test sample/tree_tests.blood --engine native --timeout 60 --show-output | tee "$out/native.log"
    grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/native.log"
    cp "$repo/fixtures/font-roles26/paragraph_tests.blood" sample/
    "$blood" --db "$vein_build_root/native-db" test sample/paragraph_tests.blood --engine native --timeout 60 --show-output | tee "$out/paragraph.log"
    grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/paragraph.log"
    [[ $(grep -c 'PARAGRAPH px=' "$out/paragraph.log") == 28 ]]
    measured=$(grep -c 'MEASURED px=' "$out/native.log")
    missing=$(grep -c 'UNSUPPORTED px=' "$out/native.log" || true)
    [[ $((measured + missing)) == 192 ]]
    if [[ $native == mac ]]; then
        [[ $missing == 0 ]]
    else
        # Two labels per missing sample, four roles, two densities and two scales.
        expected=0
        for sample in 0 2; do
            if grep -Eq "sample=$sample missing=[1-9]" "$out/candidate.log"; then
                [[ $(grep -Ec "sample=$sample missing=[1-9]" "$out/candidate.log") == 9 ]]
                expected=$((expected + 32))
            fi
        done
        [[ $missing == "$expected" ]]
    fi
fi
shasum -a 256 engine/*.blood window_lines/*.blood sample/*.blood >"$out/sources.sha256"
