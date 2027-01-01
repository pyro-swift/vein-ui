#!/usr/bin/env bash
# No Blood installation required. Each case has its own outer shell.
set -euo pipefail
helper=$(cd "$(dirname "$0")" && pwd -P)/blood-build-root.sh
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/vein-build-test.XXXXXX")
trap 'rm -rf -- "$sandbox"' EXIT
mkdir "$sandbox/sibling"
echo preserve > "$sandbox/sibling/marker"
for mode in success failure cancel replace; do
    out="$sandbox/$mode"
    mkdir "$out"
    status=0
    bash -euo pipefail -c '
        out=$1
        source "$2"
        echo "$vein_build_root" > "$out/receipt"
        mkdir "$vein_build_root/db"
        ln -s "$out/../sibling" "$vein_build_root/link"
        (cd "$vein_build_root/db"; echo live > proof)
        test -s "$vein_build_root/db/proof"
        case $3 in
            failure) exit 42 ;;
            cancel) kill -TERM "$$"; exit 99 ;;
            replace)
                mv "$vein_build_root" "$out/original"
                mkdir "$vein_build_root"
                echo foreign > "$vein_build_root/marker" ;;
        esac
    ' bash "$out" "$helper" "$mode" || status=$?
    stage=$(cat "$out/receipt")
    case "$mode" in
        success) [[ $status == 0 ]] ;;
        failure) [[ $status == 42 ]] ;;
        cancel) [[ $status == 143 ]] ;;
        replace)
            [[ $status == 1 && $(cat "$stage/marker") == foreign ]]
            test -f "$out/original/db/proof" ;;
    esac
    [[ $mode == replace || ! -e $stage ]]
    [[ $(cat "$sandbox/sibling/marker") == preserve ]]
    echo "$mode: ok"
done

# A foreground child can still be consuming the database when the outer shell
# receives TERM. Bash must finish waiting for it before removing the root.
out="$sandbox/foreground"
mkdir "$out"
cat > "$out/consumer.sh" <<'CHILD'
set -eu
kill -TERM "$PPID"
test -d "$1"
echo finished > "$2"
CHILD
status=0
bash -euo pipefail -c '
    out=$1
    source "$2"
    echo "$vein_build_root" > "$out/receipt"
    bash "$out/consumer.sh" "$vein_build_root" "$out/done"
    exit 99
' bash "$out" "$helper" || status=$?
[[ $status == 143 && $(cat "$out/done") == finished && ! -e $(cat "$out/receipt") ]]
echo "foreground: ok"
