#!/usr/bin/env bash
# Portable exact pinned CPU packet seam; no Blood execution, Wayland or window.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source="${1:?existing pinned Blood Git source directory}"
source="$(cd "$source" && pwd)"
pin=0d07ddcf89721ce27cff19f8a346029fc0f28937
[[ "$(git -C "$source" rev-parse "$pin:pkg/ui")" == 7111e3714d6d4dee768ee731dde412490493e1c9 ]]
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
cd "$work"
mkdir -p pkg/ui/mac
for name in pkg/ui/mac/ui_types.h pkg/ui/ui_clips.h; do
    git -C "$source" show "$pin:$name" > "$name"
done
patch="$root/patches/blood-v0.0.22-win-cpu-tracer"
git apply --include=pkg/ui/ui_cpu_raster.h "$patch.patch"
expected="$(awk '$2=="pkg/ui/ui_cpu_raster.h"{print $1}' "$patch.after.sha256")"
if command -v sha256sum >/dev/null 2>&1; then
    actual="$(sha256sum pkg/ui/ui_cpu_raster.h | awk '{print $1}')"
else
    actual="$(shasum -a 256 pkg/ui/ui_cpu_raster.h | awk '{print $1}')"
fi
[[ -n "$expected" && "$actual" == "$expected" ]]
"${CC:-cc}" -std=c11 -O2 -Wall -Wextra -Werror -I pkg/ui "$root/fixtures/linux-presentation/cpu_packet_test.c" -lm -o "$work/test"
"$work/test"
