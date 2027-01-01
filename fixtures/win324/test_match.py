import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "list320"))
from trace import expected, workload


class Windows(unittest.TestCase):
    def test_dropped_update(self):
        from match import verify
        trial = expected(workload())
        trial["checkpoints"].pop(5)
        with self.assertRaisesRegex(SystemExit, "checkpoint 5"):
            verify(trial)

    def test_unknown_receipt(self):
        from match import verify
        trial = expected(workload())
        trial["display"] = "Present"
        with self.assertRaisesRegex(ValueError, "display"):
            verify(trial)

    def test_driver_mismatch(self):
        from match import cohort
        observations = [dict(machine="host", adapter="gpu", driver=d, scale=1, hz=60,
                             mode="release", font="Arial", surface="hardware")
                        for d in ("a", "b")]
        with self.assertRaisesRegex(ValueError, "driver"):
            cohort(observations)

    def test_reused_native_receipt(self):
        from match import verify
        trial = expected(workload())
        trial.update(display="confirmed", receipts=["same"] * 21)
        with self.assertRaisesRegex(ValueError, "receipt"):
            verify(trial)

    def test_single_core_and_memory(self):
        from match import phase
        self.assertEqual(phase([2000, 100, 250, 260], [7000, 10000100, 400, 500]),
                         {"cpu_percent": 20, "private_bytes": 400, "rss_bytes": 500})

    def test_missing_trial(self):
        from match import compare
        import tempfile
        with tempfile.TemporaryDirectory() as d:
            with self.assertRaisesRegex(ValueError, "trials"):
                compare(Path(d))

    def test_complete_review_and_rejected_missing_image(self):
        import json
        import tempfile
        from match import compare, PINS
        trace = workload()
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            (root / "trace.json").write_text(json.dumps(trace))
            for name in ("gpui", "rune", "d3d11", "d3d12"):
                for i in range(3):
                    trial = root / f"{i}-{name}"
                    trial.mkdir()
                    data = expected(trace)
                    receipts = []
                    samples = []
                    for j, e in enumerate(trace["events"]):
                        # Add one CPU second between live setup and the first update.
                        setup = 10_000_000 if j >= 3 else 0
                        samples.append(f'{j},{e["action"]},{e["ms"]},{e["ms"]*100 + setup},400,500')
                        receipts.append(str(j) if e["visible"] else None)
                        if e["visible"]:
                            (trial / f"{j}.png").write_bytes(bytes([j]))
                    data.update(machine="test", adapter="gpu", driver="a", hz=60, mode="release",
                                font="Arial", surface="hardware", display="confirmed", receipts=receipts,
                                revision=PINS.get(name, PINS["blood"]), backend=name)
                    for filename, value in [("status", "captured"), ("scale", "1"),
                                            ("samples.csv", "\n".join(samples)), ("sha256", "a"*64),
                                            ("review.json", json.dumps(data)), ("native.txt", "test")]:
                        (trial / filename).write_text(value)
            result = compare(root)
            self.assertEqual(result["1-rune"]["live"]["cpu_percent"], 1)
            (root / "0-d3d11/5.png").unlink()
            with self.assertRaisesRegex(ValueError, "missing image"):
                compare(root)
