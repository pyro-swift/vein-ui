"""Retain raw observer samples and lossless client image hashes, including failures."""
import hashlib
import json
import subprocess
import sys
from pathlib import Path

from trace import workload


def validate_images(trace, images):
    previous = None
    for i, event in enumerate(trace["events"]):
        if not event["visible"]:
            if i in images:
                raise ValueError(f"window still visible at {i}")
            continue
        if i not in images:
            raise ValueError(f"missing image at {i}")
        if event["action"] in ("update", "scroll", "resize", "select") and previous == images[i]:
            raise ValueError(f"unchanged client at {i}")
        previous = images[i]


def report(directory):
    trace = json.loads((directory / "trace.json").read_text())
    if trace != workload():
        raise ValueError("wrong workload")
    trials = sorted(directory.glob("[0-9]-*"))
    required = {f"{i}-{name}" for i in range(3) for name in ("blood", "rune", "gpui")}
    failed = {trial.name for trial in trials} != required
    baseline = {}
    environment = None
    for trial in trials:
        images = {}
        for shot in sorted(trial.glob("*.png")):
            i = int(shot.stem)
            e = trace["events"][i]
            # Exclude native title bars. The matched Mac runs use 2x backing scale.
            pixels = subprocess.check_output(["magick", shot, "-gravity", "South", "-crop",
                                              f'{e["width"]*2}x{e["height"]*2}+0+0',
                                              "-depth", "8", "rgb:-"])
            images[i] = hashlib.sha256(pixels).hexdigest()
        status = (trial / "status").read_text()
        try:
            validate_images(trace, images)
            name = trial.name.split("-")[1]
            if baseline.setdefault(name, images) != images:
                raise ValueError("client hash differs across repeats")
            log = (trial / "stderr").read_text()
            fingerprint = tuple(line for line in log.splitlines() if line.startswith(("scale ", "CAMetalLayer ")))
            if not any(line.startswith("CAMetalLayer ") for line in fingerprint):
                raise ValueError("missing Metal observation")
            if environment is None:
                environment = fingerprint
            if fingerprint != environment or "scale 2.0 " not in log or "content 720 480" not in log:
                raise ValueError("unmatched client")
            if log.count("private_resident_bytes ") != 2:
                raise ValueError("missing private memory sample")
            samples = [row.split() for row in (trial / "samples").read_text().splitlines()]
            if len(samples) != len(trace["events"]):
                raise ValueError("missing samples")
            for i, (row, event) in enumerate(zip(samples, trace["events"])):
                size = [str(event["width"]), str(event["height"])] if event["visible"] else ["0", "0"]
                if len(row) != 9 or row[6:8] != size or (event["visible"] and row[8] != "1"):
                    raise ValueError(f"geometry or visibility mismatch at {i}")
                if row[:2] != [str(i), event["action"]] or not abs(float(row[2])*1000-event["ms"]) <= 100:
                    raise ValueError(f"missed schedule at {i}")
        except ValueError as error:
            status += f" / {error}"
        failed |= status != "0"
        print(trial.name, status)
        print((trial / "stderr").read_text(), end="")
        print((trial / "samples").read_text(), end="")
        for i, digest in images.items():
            print(i, digest)
    return failed


if __name__ == "__main__":
    sys.exit(int(report(Path(sys.argv[1]))))
