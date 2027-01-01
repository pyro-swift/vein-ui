"""Check independently reviewed Windows trial records before comparing costs."""
import csv
import hashlib
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "list320"))
from build import PINS
from report import validate_images
from trace import check, expected, workload


def verify(record):
    check(record, expected(workload()))
    if record.get("display") != "confirmed":
        raise ValueError("unknown display identity")
    receipts = record.get("receipts", [])
    if len(receipts) != len(record["checkpoints"]):
        raise ValueError("missing receipts")
    seen = set()
    for point, identity in zip(record["checkpoints"], receipts):
        if not point["visible"]:
            if identity is not None:
                raise ValueError("hidden receipt")
            continue
        if not isinstance(identity, str) or not identity.strip():
            raise ValueError("missing receipt")
        if point["action"] not in ("idle", "live", "end") and identity in seen:
            raise ValueError("stale receipt")
        seen.add(identity)


def cohort(records):
    for field in ("machine", "adapter", "driver", "scale", "hz", "mode", "font", "surface"):
        values = {record.get(field) for record in records}
        if len(values) != 1 or not all(values) or "unknown" in values:
            raise ValueError(f"unknown or unmatched {field}")
    if any(r["surface"] != "hardware" or r["mode"] != "release" or r["font"] != "Arial"
           for r in records):
        raise ValueError("expected visible hardware release trials using Arial")


def phase(start, end):
    ms = end[0] - start[0]
    ticks = end[1] - start[1]
    if ms <= 0 or ticks < 0 or min(end[2:]) <= 0:
        raise ValueError("invalid sample")
    return dict(cpu_percent=ticks / (100 * ms), private_bytes=end[2], rss_bytes=end[3])


def compare(root):
    names = ("d3d12", "d3d11", "gpui", "rune")
    trials = {root / f"{i}-{name}" for i in range(3) for name in names}
    if set(root.glob("[0-9]-*")) != trials:
        raise ValueError("need three complete interleaved trials")
    trace = workload()
    if json.loads((root / "trace.json").read_text()) != trace:
        raise ValueError("trace mismatch")
    records, binaries, samples = [], {}, {}
    for path in sorted(trials):
        name = path.name.split("-")[1]
        if (path / "status").read_text().strip() != "captured":
            raise ValueError(f"{path.name} failed")
        images = {int(p.stem): hashlib.sha256(p.read_bytes()).hexdigest() for p in path.glob("*.png")}
        validate_images(trace, images)
        record = json.loads((path / "review.json").read_text())
        verify(record)
        if not (path / "native.txt").read_text().strip():
            raise ValueError("missing native evidence")
        if record.get("revision") != PINS.get(name, PINS["blood"]):
            raise ValueError("revision mismatch")
        backend = record.get("backend")
        if not backend or backend == "unknown" or (name.startswith("d3d") and backend != name):
            raise ValueError("unverified backend")
        sha = (path / "sha256").read_text().strip()
        if len(sha) != 64 or binaries.setdefault(name, (sha, backend)) != (sha, backend):
            raise ValueError("binary or backend changed")
        record["scale"] = float((path / "scale").read_text().replace(",", "."))
        records.append(record)
        with (path / "samples.csv").open() as stream:
            rows = list(csv.reader(stream))
        if len(rows) != len(trace["events"]):
            raise ValueError("incomplete samples")
        series = []
        for i, (row, e) in enumerate(zip(rows, trace["events"])):
            if len(row) != 6 or row[:2] != [str(i), e["action"]] or not 0 <= int(row[2]) - e["ms"] <= 100:
                raise ValueError(f"invalid event {i}")
            series.append(list(map(int, row[2:])))
        samples[path.name] = series
    cohort(records)
    return {name: {"idle": phase(s[1], s[2]), "live": phase(s[2], s[8])}
            for name, s in samples.items()}


if __name__ == "__main__":
    print(json.dumps(compare(Path(sys.argv[1])), indent=2))
