#!/usr/bin/env bash
# Portable real file-backed mmap/munmap witness: no compositor, GPU or Blood.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
"${CC:-cc}" -std=c11 -O2 -Wall -Wextra -Werror -pedantic \
    "$root/fixtures/linux-presentation/mapping_gauge_test.c" -o "$work/test"
"$work/test"
