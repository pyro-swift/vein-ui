#!/usr/bin/env bash
# Exercise retained Windows adapter state without loading Win32 or claiming display.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 1 ]] || { echo "usage: $0 <Blood-v0.0.22-directory>" >&2; exit 2; }
pin=$(cd "$1" && pwd)
source_pin=0d07ddcf89721ce27cff19f8a346029fc0f28937
engine_pin=d9ca396dce89a8abe72f283d24856e9f27085314
[[ $(git -C "$pin/source" rev-parse HEAD) == "$source_pin" ]]
tc=$pin
if [[ -x $pin/bin/blood ]]; then tc=$pin/bin; fi
blood=$tc/blood
export BLOOD_STD_STORE="$tc/std-store"
mkdir -p "$repo/build"
out=$(mktemp -d "$repo/build/win-host-portable.XXXXXX")
echo "Evidence directory: $out"
source "$repo/scripts/blood-build-root.sh"
export GIT_CEILING_DIRECTORIES="$repo/build"
export BLOOD_OBJ_CACHE="$vein_build_root/objects" BLOOD_PKG_CACHE="$vein_build_root/packages" BLOOD_NO_VERDICT_CACHE=1
ws=$vein_build_root/ws
mkdir "$ws"
{
    echo "source=$source_pin engine=$engine_pin"
    "$blood" --version
    shasum -a 256 "$blood" "$BLOOD_STD_STORE/sysroot.k2"
} | tee "$out/pin.txt"
grep -q '^blood 0\.0\.22 ' "$out/pin.txt"
git -C "$pin/source" archive "$source_pin" pkg/ui pkg/abi pkg/verify | tar -xf - -C "$ws"
git -C "$repo" archive "$engine_pin" engine | tar -xf - -C "$ws"
for stage in constraint-flow overlay-anchors planned-grid composite-semantics environment live-resize win-host win-uia-ime; do
    "$repo/scripts/stage-$stage.sh" "$ws" >> "$out/patches.txt"
done
"$repo/scripts/win-retirement-owner.sh" | tee "$out/owner.txt"
"$repo/scripts/win-retirement-frame.sh" "$ws/pkg/ui/win/shell_win.c" | tee "$out/frame.txt"
bash "$repo/fixtures/win-input-authority/check-inbox.sh" "$ws/pkg/ui" "$vein_build_root" | tee "$out/inbox.txt"
cp -R "$repo/host_win" "$ws/"
# Keep the private reducer test out of the native build.
cat "$repo/fixtures/win-host/retirement_lease.blood.inc" >> "$ws/host_win/strict_session.blood"
cat "$repo/fixtures/win-host/resource_capacity.blood.inc" >> "$ws/host_win/resource_bridge.blood"
cat "$repo/fixtures/win-host/ime_visibility.blood.inc" >> "$ws/host_win/ime_clipboard.blood"
mkdir -p "$ws/fixtures"
cp -R "$repo/fixtures/win-strict-session" "$ws/fixtures/"
mkdir "$ws/fixtures/win-host-native"
cp "$repo/fixtures/win-host/native_main.blood.txt" "$ws/fixtures/win-host-native/native_main.blood"
sed -n '/^[$]NativePkg = /,/^.@$/p'  "$repo/scripts/win-host.ps1" | sed '1d;$d' > "$ws/fixtures/win-host-native/package.blood"
cd "$ws"
cat > workspace.blood <<'WORKSPACE'
Workspace { members: ["pkg/ui", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/abi", "pkg/verify", "engine", "host_win", "fixtures/win-strict-session", "fixtures/win-host-native"] }
WORKSPACE
shasum -a 256 host_win/*.blood engine/*.blood fixtures/win-strict-session/*.blood fixtures/win-host-native/*.blood > "$out/sources.sha256"
"$blood" --db "$vein_build_root/db" check host_win/input_bridge.blood fixtures/win-strict-session/main.blood fixtures/win-host-native/native_main.blood
"$blood" --db "$vein_build_root/db" test host_win/ime_clipboard.blood host_win/resource_bridge.blood host_win/strict_session.blood host_win/resize_order.blood host_win/frame_text.blood | tee "$out/tests.txt"
grep -Fq 'picked=14 executed=14 passed=14 failed=0 skipped=0 refused=0' "$out/tests.txt"
