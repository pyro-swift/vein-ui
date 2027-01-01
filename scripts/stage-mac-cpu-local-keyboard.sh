#!/usr/bin/env bash
# Explicit diagnostic only, after exact optional Mac CPU backing-paint stack.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 1 ]] || { echo "usage: $0 <staged Blood workspace>" >&2; exit 2; }
cd "$1"
p="$repo/patches/blood-v0.0.22-mac-cpu-local-keyboard"
shasum -a 256 -c "$p.before.sha256"
for name in cpu_local_authority.h cpu_local_host.h cpu_local_host.inc; do
    [[ ! -e "pkg/ui/mac/$name" && ! -L "pkg/ui/mac/$name" ]]
    want=$(awk -v path="pkg/ui/mac/$name" '$2==path {print $1}' "$p.after.sha256")
    [[ -n "$want" && $(shasum -a 256 "$repo/host_mac/native/$name" | awk '{print $1}') == "$want" ]]
done
git apply --check "$p.patch"
git apply "$p.patch"
for name in cpu_local_authority.h cpu_local_host.h cpu_local_host.inc; do
    cp "$repo/host_mac/native/$name" "pkg/ui/mac/$name"
done
shasum -a 256 -c "$p.after.sha256"
shasum -a 256 "$p.patch"
