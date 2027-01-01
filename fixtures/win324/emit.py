"""Cross-emit a staged #324 sample for native Windows compilation."""
from pathlib import Path
import re
import subprocess
import sys

compiler, stage = map(Path, sys.argv[1:])
subprocess.run([compiler.resolve(), "--db", "db", "build", "list320.main", "--target",
                "x86_64-pc-windows-msvc", "--emit-ir", "-o", "ir"], cwd=stage, check=True)
# The compiler bootstrap linker only lists compiler dependencies. Supply ui's libraries too.
package = (stage / "pkg/ui/package.blood").read_text().split("windows: Link {")[1]
libs = re.findall(r'"(\w+)"', package.split("libs: [")[1].split("]")[0])
script = stage / "ir/bootstrap.ps1"
text = script.read_text()
if text.count("blood0.res @sysLibs") != 1:
    sys.exit("unexpected bootstrap linker")
script.write_text(text.replace("blood0.res @sysLibs", "blood0.res @sysLibs " +
                               " ".join("-l" + lib for lib in libs)))
for name in ["LICENSE", "THIRD-PARTY-NOTICES.md", "pkg/ui/native/BLOOD-LICENSE.txt"]:
    path = stage / name
    if path.exists():
        (stage / "ir" / path.name).write_bytes(path.read_bytes())
