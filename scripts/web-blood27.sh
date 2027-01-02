#!/usr/bin/env bash
# Build pristine and opt-in Web probes. Use --browser for loopback-only Chrome checks.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 || ( $# == 2 && ( $2 == --browser || $2 == --choices || $2 == --lifecycle || $2 == --wrap || $2 == --draw-measure || $2 == --wrapped-runs || $2 == --anchored-runs || $2 == --passive-leaves-parent || $2 == --passive-leaves || $2 == --field-presentation || $2 == --disabled-field-presentation || $2 == --field-focus-area || $2 == --field-horizontal-reveal || $2 == --field-horizontal-reveal-passive-leaves || $2 == --passive-range || $2 == --passive-progress || $2 == --passive-separator || $2 == --popup-nav-parent || $2 == --popup-nav || $2 == --popup-exit-parent || $2 == --popup-exit || $2 == --orphan-focus || $2 == --orphan-focus-mac || $2 == --multi-list || $2 == --choice-owners-parent || $2 == --choice-owners || $2 == --field-owners || $2 == --inline-measure || $2 == --line-geometry || $2 == --mixed-baseline || $2 == --triangle-composition || $2 == --passive-heading || $2 == --passive-heading-positive || $2 == --heading-level || $2 == --passive-reading-list ) ) ]] ||
    { echo "usage: $0 <Blood-0.0.27-pin> [--browser|--choices|--lifecycle|--wrap|--draw-measure|--wrapped-runs|--anchored-runs|--passive-leaves-parent|--passive-leaves|--field-presentation|--disabled-field-presentation|--field-focus-area|--field-horizontal-reveal|--field-horizontal-reveal-passive-leaves|--passive-range|--passive-progress|--passive-separator|--popup-nav-parent|--popup-nav|--popup-exit-parent|--popup-exit|--orphan-focus|--orphan-focus-mac|--multi-list|--choice-owners-parent|--choice-owners|--field-owners|--inline-measure|--line-geometry|--mixed-baseline|--triangle-composition|--passive-heading|--passive-heading-positive|--heading-level|--passive-reading-list]" >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
if [[ ${2:-} != --orphan-focus-mac ]]; then
    clang=${WASM_CLANG:-$(command -v "$BLOOD_CC")}
    ld=${WASM_LD:-$(command -v wasm-ld || true)}
    if [[ ! -x "$ld" ]] && command -v rustc >/dev/null; then
        ld="$(rustc --print sysroot)/lib/rustlib/$(rustc -vV | awk '/^host:/ {print $2}')/bin/gcc-ld/wasm-ld"
    fi
    [[ -x "$clang" && -x "$ld" ]] || { echo 'Set WASM_CLANG and WASM_LD to installed executables' >&2; exit 2; }
    { node --version; "$ld" --version; shasum -a 256 "$clang" "$ld"; } | tee -a "$out/pin.txt"
    git --no-replace-objects -C "$pin/source" archive "$source" std tools/ui-preview | tar -xf - -C "$out/stock"
fi

copy_host() {
    cp "$1/pkg/ui/web/js/"{abi,editor,host,render,trap,window}.js "$2/"
    cp "$1/pkg/ui/linux/shaders.wgsl.inc" "$2/ui.wgsl"
    (cd "$2" && shasum -a 256 *) >"$2.sha256"
}

build_preview() (
    local build="$out/$1-build" fixture="$repo/fixtures/$2"
    if [[ $2 == web-wrapped-runs27 && ${5:-} == anchor ]]; then fixture="$fixture/anchor"; fi
    mkdir -p "$build/bc" "$out/$1"
    cp -R "$out/stock/pkg" "$out/stock/std" "$out/stock/tools" "$build/"
    cd "$build"
    mkdir pkg/preview
    cp tools/ui-preview/{frame,package}.blood "$fixture/view.blood" pkg/preview/
    echo "Workspace { members:[$members,\"std\",\"pkg/ui/web\",\"pkg/preview\"] }" >workspace.blood
    : >imports.txt
    if [[ $1 == fonts || $2 == draw-measure27 || $2 == web-wrapped-runs27 || $2 == web-passive-leaves27 || $2 == web-passive-heading27 || $2 == web-heading-level27 || $2 == web-passive-reading-list27 || $2 == web-field-presentation27 || $2 == web-disabled-field-presentation27 || $2 == field-focus-area27 || $2 == field-horizontal-reveal27 || $2 == passive-range27 || $2 == web-inline-measure27 || $2 == triangle-composition27 ]]; then
        if [[ ${4:-web-font} != stock ]]; then python3 "$repo/scripts/stage-blood27.py" . "${4:-web-font}"; fi
        if [[ $2 == line-geometry27 || $2 == mixed-baseline27 ]]; then
            local fonts
            fonts=$(cd "${LINE_GEOMETRY_FONTS:?Set LINE_GEOMETRY_FONTS to the static WOFF2 directory}" && pwd -P)
            (cd "$fonts" && shasum -a 256 -c "$repo/fixtures/line-geometry27/SHA256SUMS")
            cp "$fixture/web.html" "$out/$1/index.html"
            cp "$fonts"/figtree-latin-{400,600}-normal.woff2 "$out/$1/"
        elif [[ $2 == triangle-composition27 ]]; then
            cp "$fixture/web.html" "$out/$1/index.html"
        elif [[ $2 == web-inline-measure27 ]]; then
            cp "$fixture/index.html" "$out/$1/index.html"
        else
            local font_fixture="$repo/fixtures/font-roles26"
            (cd "$font_fixture/fonts" && shasum -a 256 -c SHA256SUMS)
            local page="$font_fixture/index.html"
            if [[ $2 == text-wrap27 || $2 == draw-measure27 || $2 == web-wrapped-runs27 || $2 == web-passive-leaves27 || $2 == web-passive-heading27 || $2 == web-heading-level27 || $2 == web-passive-reading-list27 || $2 == web-field-presentation27 || $2 == web-disabled-field-presentation27 || $2 == field-focus-area27 || $2 == field-horizontal-reveal27 || $2 == passive-range27 ]]; then page="$fixture/index.html"; fi
            cp "$page" "$font_fixture/fonts/"{*.ttf,*LICENSE.txt,SHA256SUMS} "$out/$1/"
        fi
        if [[ $1 != import-free && ${4:-web-font} != stock ]]; then
        python3 - <<'PY'
from pathlib import Path
for file, old, new in [
    ('package', 'path: "../ui/web" } }', 'path: "../ui/web" }, allow_ffi: true }'),
    ('frame', 's.surface.step_with(mut s.model, now_ns, kind, mods, a, b, draw, on)',
     'provide { ui.web.BrowserTextHost, ui.web.BrowserTextProbe } { s.surface.step_measured_with(mut s.model, now_ns, kind, mods, a, b, draw, on) }')
]:
    path = Path(f'pkg/preview/{file}.blood')
    original = path.read_text()
    if original.count(old) != 1:
        raise SystemExit(f'Unexpected preview template {path}')
    path.write_text(original.replace(old, new))
PY
        printf '%s\n' blood_web_font_metrics_v1 blood_web_measure_text_v1 >imports.txt
        fi
    else
        if [[ $2 == web-choices27 ]]; then
            python3 "$repo/scripts/stage-blood27.py" . "$4"
            if [[ $1 == legacy ]]; then
                # The old declaration has no explicit multiplicity field.
                sed 's/, multiple: true//' "$fixture/view.blood" >pkg/preview/view.blood
            else
                cp "$fixture/native_probe.blood" pkg/preview/
            fi
            node pkg/ui/web/js/window_render_test.js
        elif [[ $2 == field-owners27 ]]; then
            python3 "$repo/scripts/stage-blood27.py" . "$4"
            if [[ $1 == parent ]]; then
                cp "$fixture/legacy.blood" pkg/preview/
            else
                cp "$fixture/"{current,export,native_probe}.blood pkg/preview/
            fi
            node pkg/ui/web/js/window_render_test.js
        elif [[ $2 == choice-owners27 ]]; then
            python3 "$repo/scripts/stage-blood27.py" . "$4"
            if [[ $1 == parent ]]; then
                cp "$fixture/legacy-role.blood" pkg/preview/
            else
                cp "$fixture/"{choice-role,semantic-export,native_probe}.blood pkg/preview/
            fi
            node pkg/ui/web/js/window_render_test.js
        elif [[ $2 == multi-list27 ]]; then
            python3 "$repo/scripts/stage-blood27.py" . "$4"
            cp "$fixture/native_probe.blood" pkg/preview/
            node pkg/ui/web/js/window_render_test.js
        elif [[ $2 == web-popup-nav27 ]]; then
            python3 "$repo/scripts/stage-blood27.py" . "$4"
            cp "$fixture/native_probe.blood" pkg/preview/
            if [[ $1 != parent ]]; then cp "$fixture/wire_probe.blood" pkg/preview/; fi
            node pkg/ui/web/js/window_render_test.js
        elif [[ $2 == orphan-focus27 ]]; then
            python3 "$repo/scripts/stage-blood27.py" . "$4"
            cp "$fixture/state.blood" pkg/preview/
        elif [[ $2 == web-lifecycle27 ]]; then
            python3 "$repo/scripts/stage-blood27.py" . "$4"
        else
            cp "$fixture/native_probe.blood" pkg/preview/
        fi
        sed -e '/data-example/d' -e "s/data-height=\"134\"/data-height=\"$3\"/" tools/ui-preview/index.html >"$out/$1/index.html"
        if [[ $2 == orphan-focus27 ]]; then cp "$fixture/index.html" "$out/$1/index.html"; fi
        if [[ $1 == paint/stock ]]; then
            echo '<style>#surface{position:fixed;left:0;top:0;width:128px;margin:0;border-radius:0;outline:0;background:black}</style>' >>"$out/$1/index.html"
        fi
    fi
    export BLOOD_STD_STORE=0
    if [[ $2 == web-inline-measure27 && $1 == import-free ]]; then
        cp "$fixture/native_probe.blood" pkg/preview/
    fi
    if [[ $2 == web-wrapped-runs27 && ${5:-} == anchor ]]; then
        cp "$fixture/state.blood" pkg/preview/
        if [[ $1 == passive ]]; then cp "$repo/fixtures/web-passive-leaves27/passive_export.blood" pkg/preview/; fi
    elif [[ $2 == web-wrapped-runs27 && $1 == candidate ]]; then
        # The browser preview imports two Wasm-only services. Test the shared
        # expansion helper in a separate native package with no browser entry.
        (
            mkdir "$out/capacity"
            cp -R pkg "$out/capacity/"
            cd "$out/capacity"
            mkdir capacity
            cp "$fixture/capacity_tests.blood" capacity/
            echo 'Package {name:"capacity",version:"0.1.0",deps:[Dep{name:"ui",allow_ffi:true}]}' >capacity/package.blood
            echo "Workspace { members:[$members,\"capacity\"] }" >workspace.blood
            export BLOOD_STD_STORE="$out/toolchain/std-store"
            "$blood" --db "$out/capacity-db" test capacity/capacity_tests.blood --engine native | tee capacity.log
            grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' capacity.log
        )
    fi
    if [[ $2 == passive-range27 ]]; then
        cp "$fixture/state.blood" pkg/preview/
        if [[ ${5:-} == progress ]]; then
            (cd pkg/preview && patch -s -p0 <"$repo/fixtures/passive-progress27/view.patch")
        elif [[ ${5:-} == progress-baseline ]]; then
            (cd pkg/preview && patch -s -p0 <"$repo/fixtures/passive-progress27/baseline.patch")
        elif [[ ${5:-} == separator || ${5:-} == separator-baseline ]]; then
            (
                cd pkg/preview
                patch -s -p0 <"$repo/fixtures/passive-progress27/view.patch"
                patch -s -p0 <"$repo/fixtures/passive-separator27/common.patch"
                if [[ $5 == separator ]]; then patch -s -p0 <"$repo/fixtures/passive-separator27/candidate.patch"; fi
            )
        fi
        if [[ $4 != stock ]]; then
            cp "$repo/fixtures/web-passive-leaves27/passive_export.blood" "$repo/fixtures/web-field-presentation27/export.blood" pkg/preview/
            { echo "namespace preview"; sed -n '/^@export("read_surface_semantic_owners")/,$p' "$repo/fixtures/range-slider27/view.blood"; } >pkg/preview/owners.blood
        fi
    fi
    if [[ $2 == field-horizontal-reveal27 && $4 != stock ]]; then
        cp "$repo/fixtures/web-passive-leaves27/passive_export.blood" pkg/preview/
        if [[ $4 != web-font-radio-group-wrapped-runs-passive-leaves ]]; then
            cp "$repo/fixtures/web-field-presentation27/export.blood" pkg/preview/
        fi
    fi
    if [[ $2 == field-focus-area27 ]]; then
        cp "$fixture/state.blood" "$repo/fixtures/web-passive-leaves27/passive_export.blood" "$repo/fixtures/web-field-presentation27/export.blood" pkg/preview/
    fi
    if [[ $2 == web-disabled-field-presentation27 ]]; then
        cp "$fixture/state.blood" "$repo/fixtures/web-passive-leaves27/passive_export.blood" "$repo/fixtures/web-field-presentation27/export.blood" pkg/preview/
        if [[ $1 == candidate ]]; then
            cp "$fixture/probe.blood" pkg/preview/
            python3 - <<'DEP'
from pathlib import Path
p = Path("pkg/preview/package.blood")
s = p.read_text()
assert s.count("deps: [") == 1
p.write_text(s.replace("deps: [", 'deps: [\n        Dep { name: "ui.authority", source: .Path { path: "../ui/authority" } },'))
DEP
        fi
    fi
    if [[ $2 == web-field-presentation27 ]]; then
        cp "$fixture/state.blood" "$repo/fixtures/web-passive-leaves27/passive_export.blood" pkg/preview/
        if [[ $1 == candidate ]]; then cp "$fixture/export.blood" pkg/preview/; fi
    fi
    if [[ $2 == web-passive-leaves27 && $1 == candidate ]]; then
        cp "$fixture/passive_export.blood" pkg/preview/
    fi
    if [[ $2 == web-passive-heading27 || $2 == web-heading-level27 || $2 == web-passive-reading-list27 ]]; then
        cp "$repo/fixtures/web-passive-leaves27/passive_export.blood" pkg/preview/
    fi
    "$blood" --db "$build/db" load .
    if [[ $2 == web-inline-measure27 && $1 == import-free ]]; then
        "$blood" --db "$build/db" test pkg/preview/native_probe.blood --engine native | tee native.log
        grep -Fq 'executed=5 passed=5 failed=0 skipped=0 refused=0' native.log
    fi
    if [[ $1 != fonts && $1 != legacy && ! ( $1 == parent && ( $2 == choice-owners27 || $2 == field-owners27 ) ) && $2 != web-lifecycle27 && $2 != draw-measure27 && $2 != web-wrapped-runs27 && $2 != web-passive-leaves27 && $2 != web-passive-heading27 && $2 != web-heading-level27 && $2 != web-passive-reading-list27 && $2 != web-field-presentation27 && $2 != web-disabled-field-presentation27 && $2 != field-focus-area27 && $2 != field-horizontal-reveal27 && $2 != passive-range27 && $2 != orphan-focus27 && $2 != web-inline-measure27 && $2 != triangle-composition27 ]]; then
        if [[ $2 == web-popup-nav27 && $1 != parent ]]; then
            "$blood" --db "$build/db" test pkg/preview/native_probe.blood pkg/preview/wire_probe.blood pkg/ui/web/surface_tests.blood --engine native | tee native.log
            grep -Fq 'executed=28 passed=28 failed=0 skipped=0 refused=0' native.log
        else
            "$blood" --db "$build/db" test pkg/preview/native_probe.blood pkg/ui/web/surface_tests.blood --engine native | tee native.log
            grep -Fq 'executed=27 passed=27 failed=0 skipped=0 refused=0' native.log
        fi
    fi
    "$blood" --db "$build/db" build preview --cdylib --target wasm32-unknown-unknown --emit-ir -o "$build/ir"
    grep -Fxq 'target: wasm32-unknown-unknown' ir/MANIFEST.txt
    shasum -a 256 ir/*.ll >ir.sha256
    for file in ir/*.ll; do
        "$clang" --target=wasm32-unknown-unknown -x ir -emit-llvm -c -O0 "$file" -o "bc/$(basename "$file" .ll).bc"
    done
    shasum -a 256 -c ir.sha256 >ir-check.log
    "$ld" --gc-sections --stack-first -z stack-size=1048576 --no-entry --export-if-defined=__wasm_call_ctors \
        --export-memory --lto-O3 -O3 --strip-all --allow-undefined-file=imports.txt bc/*.bc -o "$out/$1/surface.wasm"
    node - "$out/$1/surface.wasm" <<'JS'
const fs = require('node:fs'), assert = require('node:assert/strict')
const imports = WebAssembly.Module.imports(new WebAssembly.Module(fs.readFileSync(process.argv[2])))
const expected = fs.readFileSync('imports.txt','utf8').split('\n').filter(Boolean)
assert.deepEqual(imports.map(i => [i.module, i.kind, i.name]).sort(), expected.map(name => ['env','function',name]))
console.log('Verified preview imports', expected)
JS
    copy_host . "$out/$1"
)

if [[ ${2:-} == --passive-progress || ${2:-} == --passive-separator ]]; then
    profile=web-font-radio-group-wrapped-runs-passive-leaves-field-presentation-disabled
    variant=progress
    if [[ $2 == --passive-separator ]]; then profile="$profile-progress"; variant=separator; fi
    build_preview baseline passive-range27 240 "$profile" "$variant-baseline"
    build_preview current passive-range27 240 "$profile-$variant" "$variant"
    (
        members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
        blood27_workspace "$out/progress-native" "$profile-$variant"
        cd "$out/progress-native"
        mkdir probe
        cp "$out/current-build/pkg/preview/view.blood" probe/
        cp "$repo/fixtures/passive-range27/native.blood" probe/native.blood
        if [[ $variant == separator ]]; then (cd probe && patch -s -p0 <"$repo/fixtures/passive-separator27/native.patch"); fi
        sed -i.bak "s/stock passive range and divider/passive $variant/" probe/native.blood
        rm probe/native.blood.bak
        echo 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true}]}' >probe/package.blood
        echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
        "$blood" --db "$out/progress-native-db" test probe/native.blood --engine native --show-output --timeout 60
    ) | tee "$out/progress-native.log"
    grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/progress-native.log"
    (cd "$out/current-build" && node pkg/ui/web/js/abi_check.js)
    echo "Passive $variant evidence: $out"
    exit
fi

if [[ ${2:-} == --passive-range ]]; then
    (
        members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
        mkdir "$out/native"
        cp -R "$out/stock/pkg" "$out/native/"
        cd "$out/native"
        mkdir probe
        cp "$repo/fixtures/passive-range27/"{view,native}.blood probe/
        echo 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true}]}' >probe/package.blood
        echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
        "$blood" --db "$out/native-db" test probe/native.blood --engine native --show-output --timeout 60
    ) | tee "$out/native.log"
    grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/native.log"
    build_preview baseline passive-range27 240 stock
    build_preview current passive-range27 240 web-font-radio-group-wrapped-runs-passive-leaves-field-presentation-disabled
    echo "Passive range evidence: $out"
    exit
fi

if [[ ${2:-} == --field-horizontal-reveal-passive-leaves ]]; then
    build_preview current field-horizontal-reveal27 128 web-font-radio-group-wrapped-runs-passive-leaves
    "$repo/scripts/field-horizontal-reveal-hosts.sh" "$out" --passive-leaves
    echo "ABI 2 field horizontal reveal evidence: $out"
    exit
fi

if [[ ${2:-} == --field-horizontal-reveal ]]; then
    profile=web-font-radio-group-wrapped-runs-passive-leaves-field-presentation-disabled-progress-separator
    build_preview baseline field-horizontal-reveal27 128 stock
    build_preview current field-horizontal-reveal27 128 "$profile"
    "$repo/scripts/field-horizontal-reveal-hosts.sh" "$out"
    echo "Field horizontal reveal evidence: $out"
    exit
fi

if [[ ${2:-} == --field-focus-area ]]; then
    profile=web-font-radio-group-wrapped-runs-passive-leaves-field-presentation-disabled
    build_preview web field-focus-area27 128 "$profile"
    if [[ $(uname -sm) == 'Darwin arm64' ]]; then
        members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
        blood27_workspace "$out/native" mac-field-vertical-radio
        (
            cd "$out/native"
            mkdir probe
            cp "$repo/fixtures/field-focus-area27/"{view,native}.blood probe/
            echo 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true}]}' >probe/package.blood
            echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
            "$blood" --db "$out/native-db" test probe/native.blood --engine native --show-output --timeout 60
        ) | tee "$out/native.log"
        grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$out/native.log"
    fi
    echo "Field focus area evidence: $out"
    exit
fi

if [[ ${2:-} == --disabled-field-presentation ]]; then
    parent=web-font-radio-group-wrapped-runs-passive-leaves-field-presentation
    build_preview parent web-disabled-field-presentation27 320 "$parent"
    build_preview candidate web-disabled-field-presentation27 320 "$parent-disabled"
    for file in abi.js window.js host.js editor.js render.js trap.js ui.wgsl Figtree.ttf index.html; do
        cmp "$out/parent/$file" "$out/candidate/$file"
    done
    echo "Unavailable field presentation evidence: $out"
    exit
fi

if [[ ${2:-} == --field-presentation ]]; then
    parent=web-font-radio-group-wrapped-runs-passive-leaves
    build_preview parent web-field-presentation27 320 "$parent"
    build_preview candidate web-field-presentation27 320 "$parent-field-presentation"
    for file in render.js editor.js trap.js ui.wgsl Figtree.ttf InstrumentSans.ttf index.html; do
        cmp "$out/parent/$file" "$out/candidate/$file"
    done
    echo "Field presentation evidence: $out"
    exit
fi

if [[ ${2:-} == --passive-reading-list ]]; then
    build_preview candidate web-passive-reading-list27 420 web-font-radio-group-wrapped-runs-passive-leaves-horizontal-reveal-heading-level-reading-list
    (cd "$out/candidate-build" && node pkg/ui/web/js/abi_check.js)
    node "$repo/fixtures/web-passive-reading-list27/browser.cjs" "$out/candidate" | tee "$out/reading-list.log"
    echo "Passive reading list evidence: $out"
    exit
fi

if [[ ${2:-} == --heading-level ]]; then
    build_preview candidate web-heading-level27 420 web-font-radio-group-wrapped-runs-passive-leaves-horizontal-reveal-heading-level
    (cd "$out/candidate-build" && node pkg/ui/web/js/abi_check.js)
    node "$repo/fixtures/web-heading-level27/browser.cjs" "$out/candidate" | tee "$out/heading-level.log"
    echo "Heading levels evidence: $out"
    exit
fi

if [[ ${2:-} == --passive-heading || ${2:-} == --passive-heading-positive ]]; then
    profile=web-font-radio-group-wrapped-runs-passive-leaves
    mode=--missing
    if [[ $2 == --passive-heading-positive ]]; then profile="$profile-horizontal-reveal-heading"; mode=--present; fi
    build_preview candidate web-passive-heading27 340 "$profile"
    node "$repo/fixtures/web-passive-heading27/browser.cjs" "$out/candidate" "$mode" | tee "$out/heading.log"
    echo "Passive heading evidence: $out"
    exit
fi

if [[ ${2:-} == --passive-leaves-parent || ${2:-} == --passive-leaves ]]; then
    build_preview parent web-passive-leaves27 360 web-font-radio-group-wrapped-runs
    if [[ ${2:-} == --passive-leaves ]]; then
        build_preview candidate web-passive-leaves27 360 web-font-radio-group-wrapped-runs-passive-leaves
    fi
    echo "Passive leaves evidence: $out"
    exit
fi

if [[ ${2:-} == --wrapped-runs || ${2:-} == --anchored-runs ]]; then
    variant=ordinary height=440
    if [[ $2 == --anchored-runs ]]; then variant=anchor height=420; fi
    build_preview parent web-wrapped-runs27 "$height" web-font-radio-group "$variant"
    build_preview candidate web-wrapped-runs27 "$height" web-font-radio-group-wrapped-runs "$variant"
    if [[ $2 == --anchored-runs ]]; then
        build_preview passive web-wrapped-runs27 "$height" web-font-radio-group-wrapped-runs-passive-leaves "$variant"
    fi
    for file in abi.js editor.js host.js render.js trap.js window.js ui.wgsl Figtree.ttf index.html; do
        cmp "$out/parent/$file" "$out/candidate/$file"
    done
    echo "Wrapped runs evidence: $out"
    exit
fi

if [[ ${2:-} == --triangle-composition ]]; then
    [[ $(uname -sm) == "Darwin arm64" ]] || { echo 'Triangle composition pairing requires headless Metal on arm64 macOS' >&2; exit 2; }
    blood27_workspace "$out/native" mac
    (
        cd "$out/native"
        mkdir preview
        cp "$repo/fixtures/triangle-composition27/"{view,native}.blood preview/
        echo 'Package {name:"preview",version:"0.1.0",entry:"preview.main",caps:[.Stdio],deps:[Dep{name:"ui",allow_ffi:true}]}' >preview/package.blood
        members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
        echo "Workspace { members:[$members,\"preview\"] }" >workspace.blood
        "$blood" --db "$out/native-db" load .
        "$blood" --db "$out/native-db" build preview.main -o "$out/triangle-pixels"
    )
    "$out/triangle-pixels" >"$out/triangle-metal.txt"
    build_preview triangle triangle-composition27 256 web
    node "$repo/fixtures/triangle-composition27/browser.cjs" "$out/triangle" "$out/triangle-metal.txt" | tee "$out/triangle-composition.jsonl"
    echo "Triangle composition evidence: $out"
    exit
fi

if [[ ${2:-} == --mixed-baseline ]]; then
    [[ $(uname -sm) == "Darwin arm64" ]] || { echo 'Mixed baseline pairing requires headless Metal on arm64 macOS' >&2; exit 2; }
    fonts=$(cd "${LINE_GEOMETRY_FONTS:?Set LINE_GEOMETRY_FONTS to the static WOFF2 directory}" && pwd -P)
    (cd "$fonts" && shasum -a 256 -c "$repo/fixtures/line-geometry27/SHA256SUMS")
    blood27_workspace "$out/native" mac-font
    (
        cd "$out/native"
        mkdir preview
        cp "$repo/fixtures/mixed-baseline27/"{view,native}.blood preview/
        echo 'Package {name:"preview",version:"0.1.0",entry:"preview.main",caps:[.Stdio,.Env],deps:[Dep{name:"ui",allow_ffi:true}]}' >preview/package.blood
        members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
        echo "Workspace { members:[$members,\"preview\"] }" >workspace.blood
        "$blood" --db "$out/native-db" load .
        "$blood" --db "$out/native-db" build preview.main -o "$out/mixed-rows"
    )
    "$out/mixed-rows" "$fonts"/figtree-latin-{400,600}-normal.woff2 >"$out/mixed-metal.txt"
    build_preview fonts mixed-baseline27 280 web-font
    node "$repo/fixtures/mixed-baseline27/browser.cjs" "$out/fonts" "$out/mixed-metal.txt" | tee "$out/mixed-baseline.jsonl"
    echo "Mixed baseline evidence: $out"
    exit
fi

if [[ ${2:-} == --line-geometry ]]; then
    build_preview fonts line-geometry27 320 web-font
    node "$repo/fixtures/line-geometry27/web.cjs" "$out/fonts" | tee "$out/web-geometry.jsonl"
    echo "Web line geometry evidence: $out"
    exit
fi

if [[ ${2:-} == --inline-measure ]]; then
    parent=web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus-tab-exit-select-only
    candidate=$parent-inline-anchor-hug-draw-measure
    build_preview parent web-inline-measure27 480 "$parent"
    build_preview candidate web-inline-measure27 480 "$candidate"
    build_preview import-free web-inline-measure27 480 "$candidate"
    for file in host.js window.js abi.js render.js editor.js trap.js ui.wgsl; do
        cmp "$out/parent/$file" "$out/candidate/$file"
        cmp "$out/parent/$file" "$out/import-free/$file"
    done
    node "$out/candidate-build/pkg/ui/web/js/window_render_test.js"
    echo "Inline anchor and draw measure evidence: $out"
    exit
fi

if [[ ${2:-} == --field-owners ]]; then
    parent=web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus-tab-exit-select-only
    build_preview parent field-owners27 340 "$parent"
    build_preview candidate field-owners27 340 "$parent-fields"
    for pair in 'control parent candidate' 'compat candidate parent'; do
        read -r target host wasm <<< "$pair"
        mkdir "$out/$target"
        cp "$out/$wasm/"{index.html,surface.wasm} "$out/$target/"
        copy_host "$out/$host-build" "$out/$target"
    done
    if [[ $(uname -sm) == "Darwin arm64" ]]; then
        blood27_workspace "$out/mac" mac-orphan-portal-focus-multiple-lists-inline-anchor-hug-select-only-fields
        (
            cd "$out/mac"
            mkdir probe
            cp "$repo/fixtures/field-owners27/"{view,current,direct_tests}.blood probe/
            echo 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true}]}' >probe/package.blood
            members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
            echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
            "$blood" --db "$out/mac-db" test probe/direct_tests.blood --engine native --show-output --timeout 60
        ) | tee "$out/mac.log"
        grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$out/mac.log"
    fi
    echo "Field owner previews: $out"
    exit
fi

if [[ ${2:-} == --choice-owners-parent || ${2:-} == --choice-owners ]]; then
    parent=web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus-tab-exit
    if [[ $2 == --choice-owners-parent ]]; then
        build_preview parent choice-owners27 500 "$parent"
    else
        build_preview parent choice-owners27 500 "$parent"
        build_preview candidate choice-owners27 500 "$parent-select-only"
    fi
    echo "Choice owner previews: $out"
    exit
fi

if [[ ${2:-} == --multi-list ]]; then
    parent=web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus
    build_preview web multi-list27 320 "$parent"
    if [[ $(uname -sm) == "Darwin arm64" ]]; then
        profile=mac-orphan-portal-focus-multiple-lists
        blood27_workspace "$out/mac" "$profile"
        (
            cd "$out/mac"
            mkdir probe
            cp "$repo/fixtures/multi-list27/"{view,native_probe}.blood probe/
            echo 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true}]}' >probe/package.blood
            members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
            echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
            "$blood" --db "$out/mac-db" test probe/native_probe.blood --engine native --show-output --timeout 60
        ) | tee "$out/mac.log"
        grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/mac.log"
    fi
    echo "Multiple list evidence: $out"
    exit
fi

if [[ ${2:-} == --orphan-focus || ${2:-} == --orphan-focus-mac ]]; then
    [[ $(uname -sm) == "Darwin arm64" ]] || exit 2
    fixture="$repo/fixtures/orphan-focus27"
    status=0
    for profile in mac-field-focus mac-orphan-portal-focus; do
        blood27_workspace "$out/$profile" "$profile"
        (
            cd "$out/$profile"
            mkdir panel
            cp "$fixture/"{view,native_tests}.blood panel/
            printf 'namespace preview\nfn historical()->bool {%s}\n' "$([[ $profile == mac-field-focus ]] && echo true || echo false)" >panel/expect.blood
            echo 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true}]}' >panel/package.blood
            members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
            echo "Workspace { members:[$members,\"panel\"] }" >workspace.blood
            "$blood" --db "$out/$profile-db" test panel/native_tests.blood --engine native --show-output --timeout 60
        ) | tee "$out/$profile.log" || status=1
        grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$out/$profile.log" || status=1
    done
    if [[ $2 == --orphan-focus-mac ]]; then
        echo "Orphan focus Mac evidence: $out"
        exit "$status"
    fi
    parent=web-hover-focus-choices-lifecycle-popup-nav
    build_preview parent orphan-focus27 240 "$parent"
    build_preview candidate orphan-focus27 240 "$parent-orphan-portal-focus"
    for file in host.js window.js abi.js render.js editor.js trap.js ui.wgsl; do
        cmp "$out/parent/$file" "$out/candidate/$file"
    done
    echo "Orphan focus evidence: $out"
    exit "$status"
fi

if [[ ${2:-} == --popup-exit-parent || ${2:-} == --popup-exit ]]; then
    profile=web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus
    if [[ ${2:-} == --popup-exit-parent ]]; then
        build_preview baseline web-popup-nav27 500 "$profile"
    else
        build_preview exit web-popup-nav27 500 "$profile-tab-exit"
    fi
    echo "Popup exit preview: $out"
    exit
fi

if [[ ${2:-} == --popup-nav-parent || ${2:-} == --popup-nav ]]; then
    parent=web-hover-focus-choices-lifecycle
    if [[ ${2:-} == --popup-nav-parent ]]; then
        build_preview parent web-popup-nav27 500 "$parent"
    else
        build_preview candidate web-popup-nav27 500 "$parent-popup-nav"
    fi
    echo "Popup navigation previews: $out"
    exit
fi

if [[ ${2:-} == --draw-measure ]]; then
    parent=web-font-hover-focus-choices-lifecycle
    build_preview control draw-measure27 480 "$parent"
    build_preview candidate draw-measure27 480 "$parent-draw-measure"
    build_preview import-free draw-measure27 480 "$parent-draw-measure"
    for file in host.js window.js abi.js render.js editor.js trap.js ui.wgsl Figtree.ttf; do
        cmp "$out/control/$file" "$out/candidate/$file"
    done
    echo "Draw measure evidence: $out"
    exit
fi

if [[ ${2:-} == --wrap ]]; then
    [[ $(uname -sm) == "Darwin arm64" ]] || exit 2
    fixture="$repo/fixtures/text-wrap27"
    blood27_workspace "$out/native" mac-font
    (
        cd "$out/native"
        mkdir pkg/preview
        cp "$fixture/"*.blood pkg/preview/
        echo 'Package {name:"preview",version:"0.1.0",entry:"preview.main",caps:[.Stdio,.Env],deps:[Dep{name:"ui",allow_ffi:true}]}' >pkg/preview/package.blood
        # Direct Scene only; the mac-font stage does not adapt ui.app's runner tests.
        members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
        echo "Workspace { members:[$members,\"pkg/preview\"] }" >workspace.blood
        "$blood" --db "$out/db" load .
        "$blood" --db "$out/db" build preview.main -o "$out/widths"
    )
    build_preview fonts text-wrap27 480
    "$out/widths" "$out/fonts/Figtree.ttf" | tee "$out/metal.txt"
    echo "Wrap evidence: $out"
    exit
fi

if [[ ${2:-} == --lifecycle ]]; then
    build_preview ordinary web-lifecycle27 240 web-hover-focus-choices-lifecycle
    build_preview fonts web-lifecycle27 240 web-font-hover-focus-choices-lifecycle
    for spec in 'ordinary web-hover-focus-choices' 'fonts web-font-hover-focus-choices'; do
        read -r lane profile <<< "$spec"
        blood27_workspace "$out/$lane-parent" "$profile"
        mkdir "$out/$lane-control"
        cp "$out/$lane/"* "$out/$lane-control/"
        copy_host "$out/$lane-parent" "$out/$lane-control"
        cmp "$out/$lane/surface.wasm" "$out/$lane-control/surface.wasm"
    done
    echo "Lifecycle previews: $out"
    exit
fi

if [[ ${2:-} == --choices ]]; then
    build_preview legacy web-choices27 240 web-font-hover-focus
    build_preview choices web-choices27 240 web-font-hover-focus-choices
    for pair in 'control legacy choices' 'compat choices legacy'; do
        read -r target host wasm <<< "$pair"
        mkdir "$out/$target"
        cp "$out/$wasm/"{index.html,surface.wasm} "$out/$target/"
        copy_host "$out/$host-build" "$out/$target"
    done
    # A previously shipped choices host must not interpret the added owner
    # bits as a new action target. Rebuild its exact UI source from the parent.
    mkdir -p "$out/previous-build/pkg" "$out/previous"
    cp -R "$out/legacy-build/pkg/ui" "$out/previous-build/pkg/"
    git -C "$repo" show ee47770b42461ae73575dfb9d40f678f3f941998:patches/blood-v0.0.27-web-choices.patch |
        (cd "$out/previous-build" && git apply --whitespace=nowarn -)
    PYTHONPATH="$repo/scripts" python3 -B - "$out/previous-build/pkg/ui" <<'PYTHON'
from blood27_stage import ui_digest
from pathlib import Path
import sys
assert ui_digest(Path(sys.argv[1])) == "fdf26f12b38d1e0caba04385732eca5b3be709636b19a34c5c3178184fcc851e"
PYTHON
    cp "$out/choices/"{index.html,surface.wasm} "$out/previous/"
    copy_host "$out/previous-build" "$out/previous"
    echo "Choice previews: $out"
    exit
fi

build_preview triangles web-triangle26 240
build_preview paint/stock blood26-view-paint 64
build_preview fonts font-roles26
blood27_workspace "$out/web" web
for pair in 'triangles patched' 'paint/stock paint/patched'; do
    read -r original staged <<< "$pair"
    mkdir "$out/$staged"
    cp "$out/$original/"{index.html,surface.wasm} "$out/$staged/"
    copy_host "$out/web" "$out/$staged"
    cmp "$out/$original/surface.wasm" "$out/$staged/surface.wasm"
done
if [[ ${2:-} == --browser ]]; then
    unset LANES DPRS RAW_ONLY
    export WEB_COMPOSITION=1 CHROME_PATH="${CHROME:?Set CHROME to the local executable}"
    node "$repo/fixtures/web-composition26/pixels.cjs" "$out/patched" | tee "$out/composition.log"
    node "$repo/fixtures/web-triangle26/smoke.cjs" "$out/patched" | tee "$out/triangles.log"
    node "$repo/fixtures/web-triangle26/zoom.cjs" "$out/patched" | tee "$out/zoom.log"
    node "$repo/fixtures/blood26-view-paint/probe.cjs" "$out/paint" | tee "$out/paint.log"
    node "$repo/fixtures/font-roles26/browser.cjs" "$out/fonts" "$out/captures" | tee "$out/fonts.log"
fi
echo "Web evidence: $out"
