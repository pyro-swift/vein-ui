#!/usr/bin/env python3
"""Invoke via scripts/run-mac-onscreen-gates.sh <build> --list320."""
from contextlib import redirect_stdout
import os
import subprocess
import sys
import tempfile
from pathlib import Path

from report import report
from trace import canonical, workload

build = Path(sys.argv[1]).resolve()
out = Path(tempfile.mkdtemp(prefix="trials-", dir=build))
print(out, flush=True)
trace = out / "trace.json"
trace.write_text(canonical(workload()))
subprocess.run(["clang", "-fobjc-arc", "-framework", "Cocoa", Path(__file__).with_name("observer.m"),
                "-o", out / "observer"], check=True)
failed = False
names = ["blood", "rune", "gpui"]
for i in range(3):
    for name in names[i:] + names[:i]:
        trial = out / f"{i}-{name}"
        trial.mkdir()
        binary = build / name / ("" if name == "blood" else "target/release") / f"list320-{name}"
        with (trial / "stderr").open("w") as log, (trial / "samples").open("w") as samples:
            if not binary.is_file():
                status = "missing binary"
            else:
                app = subprocess.Popen([binary], cwd=trial, stdout=log, stderr=log,
                                       stdin=subprocess.PIPE, env=dict(os.environ, LIST320_PIPE="1"))
                pipe = app.stdin.fileno()
                try:
                    status = subprocess.run([out / "observer", str(app.pid), trace, str(pipe)],
                                            cwd=trial, pass_fds=(pipe,),
                                            stdout=samples, stderr=log, timeout=36).returncode
                except subprocess.TimeoutExpired:
                    status = "observer timeout"
                finally:
                    app.stdin.close()
                    if app.poll() is None:
                        app.terminate()
                        try:
                            app.wait(timeout=3)
                        except subprocess.TimeoutExpired:
                            app.kill()
                            app.wait()
        print(trial.name, status, flush=True)
        (trial / "status").write_text(str(status))
        failed |= status != 0
with (out / "record.txt").open("w") as record:
    with redirect_stdout(record):
        failed |= report(out)
print("Review client pixels against trace.py expected before comparing costs.")
sys.exit(int(failed))
