#!/usr/bin/env bash
# Run from the disposable .22 workspace. Select one whole host package so
# private tests appended to an owner cannot fall outside a file allowlist.
set -euo pipefail
[[ $# == 5 ]] || { echo "usage: $0 <blood> <db> <evidence> <package-dir> <count>" >&2; exit 2; }
blood=$1 db=$2 out=$3 package=$4 count=$5
[[ $count =~ ^[1-9][0-9]*$ ]]
export LC_ALL=C

run_suite() {
    local log=$1
    shift
    "$blood" --db "$db" test "$package/" "$@" 2>&1 | tee "$log"
    if grep -Eq 'omitted=[1-9]' "$log"; then
        echo "Blood omitted tests in $package" >&2
        exit 1
    fi
}

# Compare the names as well as the count. Blood .22 lists direct tests as
# namespace.name (depth 0, Direct) native.
run_suite "$out/list.txt" --list
grep -Fxq "ok listed=$count picked=$count executed=0 passed=0 failed=0 skipped=0 refused=0" "$out/list.txt"
sed -n 's/^[[:space:]]*test "\(.*\)"[[:space:]]*{.*/\1/p' "$package"/*.blood | sort > "$out/declared.txt"
sed -n 's/^[^.]*\.\(.*\) (depth 0, Direct) native$/\1/p' "$out/list.txt" | sort > "$out/selected.txt"
diff -u "$out/declared.txt" "$out/selected.txt"
[[ $(wc -l < "$out/selected.txt") -eq $count ]] || {
    echo "Expected $count direct tests in $package" >&2
    exit 1
}
run_suite "$out/tests.txt"
grep -Fxq "ok listed=0 picked=$count executed=$count passed=$count failed=0 skipped=0 refused=0" "$out/tests.txt"
