#!/usr/bin/env bash
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
source_dir="${1:?usage: stage-win-cpu-interactive.sh <staged-source-dir-with-win-cpu-tracer>}"
cd "$source_dir"
shasum -a 256 -c "$repo_root/patches/blood-v0.0.22-win-cpu-interactive.before.sha256"
git apply --check "$repo_root/patches/blood-v0.0.22-win-cpu-interactive.patch"
git apply "$repo_root/patches/blood-v0.0.22-win-cpu-interactive.patch"
shasum -a 256 -c "$repo_root/patches/blood-v0.0.22-win-cpu-interactive.after.sha256"
echo "Staged win-cpu-interactive patch cleanly in $source_dir"
