#!/usr/bin/env bash
# Compiles the exact staged resize/paint routines against a small Win32 test seam.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
cd "$work"
prefix="$root/patches/blood-v0.0.22-win-cpu-tracer"
git apply --include=pkg/ui/win/cpu_win.c "$prefix.patch"
python3 - "$prefix.after.sha256" <<'PY'
import hashlib,pathlib,sys
p=pathlib.Path("pkg/ui/win/cpu_win.c")
expected=next(x.split()[0] for x in pathlib.Path(sys.argv[1]).read_text().splitlines() if x.split()[1]==str(p))
assert hashlib.sha256(p.read_bytes()).hexdigest()==expected
s=p.read_text()
def block(a):
    start=s.index(a); opening=s.index("{",start); depth=1;i=opening+1
    while depth:
        depth+=(s[i]=="{")-(s[i]=="}");i+=1
    return s[start:i]
parts=["#define PIXEL_CAP (16u*1024u*1024u)","typedef struct UiCpu UiCpu;",
       block("typedef struct Bitmap")+" Bitmap;",block("struct UiCpu {")+";",
       block("static void dispose("),block("static bool client_matches_logical("),
       block("bool ui_cpu_resize("),block("void ui_cpu_refuse("),block("void ui_cpu_hide("),
       block("bool ui_cpu_paint("),block("uint64_t ui_cpu_paint_witness(")]
pathlib.Path("resize_impl.inc").write_text("\n".join(parts))
PY
"${CC:-cc}" -std=c11 -O1 -Wall -Wextra -Werror -I "$work" "$root/fixtures/win-cpu-shell/resize_portable.c" -lm -o "$work/test"
python3 - "$work/test" "$work" <<'PYRUN'
import subprocess,sys
raise SystemExit(subprocess.run([sys.argv[1]],env={"HOME":sys.argv[2],"TMPDIR":sys.argv[2],"PATH":"/usr/bin:/bin"},stdin=subprocess.DEVNULL,timeout=5).returncode)
PYRUN
