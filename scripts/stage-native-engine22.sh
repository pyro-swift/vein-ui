#!/usr/bin/env bash
# Stage qualified .22 sources into a fresh native verifier workspace.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
out=$1
[[ -d "$out/ws" && ! -e "$out/ws/engine" ]] || exit 2
paths=(engine)
case ${2:-} in
    replay) paths+=(fixtures/render-replay/consumer.blood) ;; # .22 predates Image
    assets|'') ;;
    *) exit 2 ;;
esac
engine_rev=d9ca396dce89a8abe72f283d24856e9f27085314
git -C "$repo" archive "$engine_rev" "${paths[@]}" | tar -xf - -C "$out/ws"
echo "$engine_rev" >"$out/engine.txt"
# Scan the exact archived engine, even in a sparse verification workspace.
files=("$out/ws/engine/"*.blood)
if [[ ${2:-} == assets ]]; then files+=("$repo/assets/"*.blood); fi
if grep -nE 'ui\.Window|MacReceiptHost|WinReceiptHost|LinuxHost|vein_host_(mac|win|linux)|blood_(mac|ui_win|linux)_' "${files[@]}"; then
    echo "FAIL: native references in portable sources" >&2
    exit 1
else
    [[ $? == 1 ]] || exit 1
fi
