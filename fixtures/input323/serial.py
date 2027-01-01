#!/usr/bin/env python3
"""One owned window per trial, invoked only from the serial Mac gate."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

failed = False
root = Path(sys.argv[1]).resolve()
out = Path(tempfile.mkdtemp(prefix="trials-", dir=root))
print(out, flush=True)
observer = out / "observe"
subprocess.run(["clang", "-fobjc-arc", "-framework", "Cocoa", "-framework", "ApplicationServices",
                Path(__file__).with_name("observe.m"), "-o", observer], check=True)
cases = [(k, p, 0) for p in "bda" for k in "tsxfbe"]
cases += [(k, "d", n) for n, keys in enumerate(["ts", "xf", "be", "xf"], 1) for k in keys]
cases += [(k, "a", 1) for k in "ts"]
for name in os.getenv("CONTROLS323", "blood rune gpui").split():
    binary = (root / name if name == "blood" else root / name / "target/release") / f"input323-{name}"
    for key, phase, change in cases:
        case = key + phase + str(change)
        if os.getenv("CASES323") and case not in os.environ["CASES323"].split():
            continue
        with (out / f"{name}-{case}.txt").open("wb") as log:
            process = subprocess.Popen([binary], stdout=log, stderr=log, env=dict(
                os.environ, KEY323=key, PHASE323=phase, CHANGE323=str(change)))
            try:
                time.sleep(.1)
                obs = subprocess.run([observer, str(process.pid)], stdout=log, stderr=log, timeout=4)
                if obs.returncode:
                    log.write(f"OBSERVER_EXIT {obs.returncode}\n".encode())
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()
                log.write(b"TIMEOUT\n")
            finally:
                if process.poll() is None:
                    process.kill()
                    process.wait()
            failed |= process.returncode != 0
            log.write(f"EXIT {process.returncode}\n".encode())
            print(name, case, process.returncode, flush=True)
if failed:
    sys.exit("Incomplete trial. Check the retained traces.")
