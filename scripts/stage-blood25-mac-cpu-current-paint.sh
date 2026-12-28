#!/bin/bash
# Optional diagnostic carry on the verified #207 stage, never the stock pin.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 1 ]] || { echo "usage: $0 <disposable Blood workspace, after #207>" >&2; exit 2; }
cd "$1"
trap 'printf "%s\n" "Stage failed; discard this disposable workspace." >&2' ERR
# The ordinary Runner patch supersedes the receipt patch's shell_mac.m.
shasum -a 256 -c "$repo/patches/blood-v0.0.25-composite.after.sha256"
awk '$2 != "pkg/ui/mac/shell_mac.m"' "$repo/patches/blood-v0.0.25-mac-receipts.after.sha256" | shasum -a 256 -c
shasum -a 256 -c "$repo/patches/blood-v0.0.25-mac-runner-receipts.after.sha256"
export GIT_CEILING_DIRECTORIES="$(dirname "$PWD")"
p="$repo/patches/blood-v0.0.25-mac-cpu-current-paint"
shasum -a 256 -c "$p.before.sha256"
git apply --check "$p.patch"
git apply "$p.patch"
shasum -a 256 -c "$p.after.sha256"
shasum -a 256 "$p.patch"
