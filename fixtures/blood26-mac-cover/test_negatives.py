"""Both recorded failures must survive independent strict and research replay."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


CHECK = Path(__file__).with_name("check.py")
EVIDENCE = CHECK.parents[2] / "evidence/blood26-mac-cover"
STALE = EVIDENCE / "stale/trial-periodic.log"


class CoverNegatives(unittest.TestCase):
    def rejected(self, log, error, *options):
        result = subprocess.run([sys.executable, CHECK, *options, log], capture_output=True, text=True)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(result.stderr, f"trial-periodic.log: {error}\n")
        self.assertEqual(result.stdout, "")

    def test_arrival_after_presentation_lacks_timed_recovery(self):
        log = EVIDENCE / "arrival/trial-periodic.log"
        self.rejected(log, "stale partial at receipt")
        self.rejected(log, "stale partial at receipt, missing timed catch-up", "--research")

    def test_arrival_before_presentation_rejects_even_a_fast_catch_up(self):
        self.rejected(STALE, "stale first drawable partial")
        self.rejected(STALE, "stale first drawable partial", "--research")

    def test_delayed_report_after_catch_up_cannot_hide_the_first_drawable(self):
        first = "drawable value=10 presented_ns=1975187686829751\n"
        trace = STALE.read_text().replace(first, "").replace("interval hidden", first + "interval hidden")
        with tempfile.TemporaryDirectory() as tmp:
            log = Path(tmp) / STALE.name
            log.write_text(trace)
            self.rejected(log, "stale first drawable partial")
            self.rejected(log, "stale first drawable partial", "--research")

    def test_recovery_needs_exact_frame_time_and_timely_ax(self):
        # Synthetic only. Move delivery to one ns after presentation to reach the recovery checks.
        trace = STALE.read_text().replace("1975187685247375", "1975187686829752")
        with tempfile.TemporaryDirectory() as tmp:
            log = Path(tmp) / STALE.name
            log.write_text(trace.replace("serial=10 presented_ns=1975187720163042",
                                         "serial=10 presented_ns=1975187720163043"))
            self.rejected(log, "unconfirmed next drawable partial", "--research")
            log.write_text(trace.replace("1975187724458833", "1975187800123166"))
            self.rejected(log, "late publication partial", "--research")


if __name__ == "__main__":
    unittest.main()
