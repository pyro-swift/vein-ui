"""Replay the real offscreen and owned-window trace, including corruptions."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
CAPTURE = HERE.parents[1] / "evidence/resource-gauges-mac-140/flights22"


class MacOwnershipTests(unittest.TestCase):
    def check(self, text, *, owned=True, valid=False):
        with tempfile.TemporaryDirectory() as tmp:
            trace = Path(tmp) / "trace"
            trace.write_text(text)
            output = Path(tmp) / "summary"
            proc = subprocess.run([sys.executable, "-I", HERE / "verify_mac.py", trace, output,
                                   "--confirm-owned-window" if owned else ""],
                                  capture_output=True, text=True, timeout=5)
            self.assertEqual(proc.returncode == 0, valid, proc.stderr)
            self.assertEqual(output.exists(), valid)
            if valid and owned:
                self.assertEqual(output.read_bytes(), (CAPTURE / "native_summary.json").read_bytes())

    def test_observer_and_teardown(self):
        text = (CAPTURE / "native_gauge.txt").read_text()
        self.check(text, valid=True)
        headless = "".join(line for line in text.splitlines(True) if not line.startswith("NATIVE_GAUGE_CPU "))
        self.check(headless, owned=False, valid=True)
        self.check(headless)
        self.check(text, owned=False)
        self.check(text.split("\n", 1)[1])
        for field, bad in [
            ("completed=12", "completed=11"), ("remaining=0", "remaining=1 remaining=0"),
            ("peak=1", "peak=2"), ("pending_slots=0", "pending_slots=1"),
            ("gpu_resident_known=0", "gpu_resident_known=1"),
            ("image_span=0", "image_span=8"), ("acquired=2 retired=2", "acquired=1 retired=1"),
            ("handle_live=0", "handle_live=1"), ("MAC_NATIVE_GAUGE_OK", ""),
        ]:
            with self.subTest(field=field):
                self.assertIn(field, text)
                self.check(text.replace(field, bad, 1))


if __name__ == "__main__":
    unittest.main()
