import json
import subprocess
import sys
import unittest
from pathlib import Path


def replay(*args, data=None):
    return subprocess.run([sys.executable, str(Path(__file__).with_name("trace.py")), *args],
                          text=True, input=json.dumps(data), capture_output=True)


class Replay(unittest.TestCase):
    def test_workload(self):
        result = replay("export")
        self.assertEqual(result.returncode, 0, result.stderr)
        trace = json.loads(result.stdout)
        self.assertEqual(len(trace["rows"]), 10000)
        self.assertEqual(trace["rows"][-1], "Row 10000")
        self.assertEqual(trace["events"][-1]["selected"], 9999)
        self.assertEqual(trace["events"][-1]["offset"], 239520)

    def test_drop_update(self):
        result = replay("expected")
        self.assertEqual(result.returncode, 0, result.stderr)
        data = json.loads(result.stdout)
        self.assertEqual(replay("check", data=data).returncode, 0)
        points = data["checkpoints"]
        self.assertEqual(points[-1]["labels"][-2], "> Row 09999  Value 5")
        self.assertEqual(points[-1]["first"], 9981)
        self.assertEqual(points[5]["updates"], 3)
        points.pop(5)
        self.assertIn("checkpoint 5", replay("check", data=data).stderr)

    def test_reject_stale_frame_even_with_matching_endpoint(self):
        data = json.loads(replay("expected").stdout)
        self.assertEqual(data["digest"], "6ad33d6c00ba4aeecebf3d1103fab82efccfac6762a56ca25551393b57d05dcc")
        data["checkpoints"][5]["labels"] = data["checkpoints"][4]["labels"]
        self.assertNotEqual(replay("check", data=data).returncode, 0)

    def test_an_unchanged_window_cannot_complete_an_update(self):
        from report import validate_images
        trace = json.loads(replay("export").stdout)
        with self.assertRaisesRegex(ValueError, "unchanged.*3"):
            validate_images(trace, {i: "same" for i in range(21) if i != 18})

    def test_reject_incomplete_batch(self):
        import tempfile
        from report import report
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)
            (path / "trace.json").write_text(replay("export").stdout)
            self.assertTrue(report(path))
