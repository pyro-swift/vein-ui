#!/usr/bin/env bash
# Test the .22 selection guard on CI without a compiler or a native SDK.
set -euo pipefail
guard=$(cd "$(dirname "$0")" && pwd)/test-native-package22.sh
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
mkdir host
echo 'test "restored field" {}' > host/owner.blood
cat > blood <<'STUB'
#!/usr/bin/env bash
set -eu
[[ $4 == host/ ]]
if [[ ${5:-} == --list ]]; then
    echo "host.${name:-restored field} (depth 0, Direct) native"
    echo "ok listed=1 picked=1 executed=0 passed=0 failed=0 skipped=0 refused=0"
else
    echo "query-v2 test scope=local omitted=${omitted:-0} (use --all-reaching)" >&2
    echo "ok listed=0 picked=1 executed=1 passed=1 failed=0 skipped=0 refused=0"
fi
STUB
chmod +x blood
check=(bash "$guard" ./blood db . host 1)
"${check[@]}" > positive.log
if name="another test" "${check[@]}" > wrong-name.log 2>&1; then
    echo "Accepted an unrelated test with the same pass count" >&2
    exit 1
fi
grep -Fq -- '-restored field' wrong-name.log
if omitted=1 "${check[@]}" > missing.log 2>&1; then
    echo "Ignored an omitted test" >&2
    exit 1
fi
grep -Fq 'Blood omitted tests' missing.log
echo NATIVE_SELECTION_OK
