"""Replay the cover checker CLI on scratch copies of the recorded consumer traces."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


CHECK = Path(__file__).with_name("check.py")
EVIDENCE = CHECK.parents[2] / "evidence/blood26-mac-cover"
TRIAL = (EVIDENCE / "trial-periodic.log").read_text()


class CoverCheck(unittest.TestCase):
    def replay(self, text, error=None, name="trial-periodic.log"):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / name
            path.write_text(text)
            result = subprocess.run([sys.executable, CHECK, path], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0 if error is None else 1, result.stdout + result.stderr)
        if error:
            self.assertIn(error, result.stderr)

    def test_profile_and_mode_cannot_be_downgraded_by_renaming(self):
        trace = (EVIDENCE / "receipt-meter-idle.log").read_text()
        for name in ("receipts-idle.log", "receipt-meter-rest.log", "ws-idle.log"):
            with self.subTest(name=name):
                self.replay(trace, "profile or mode", name)
        self.replay((EVIDENCE / "trial-idle.log").read_text(), "profile or mode", "stock-meter-idle.log")

    def test_each_reveal_gets_its_own_wake(self):
        no_full = TRIAL.replace("Exposure wake\nocclusion uncover", "occlusion uncover")
        for destination in ("occlusion partial", "interval hidden", "interval uncover"):
            with self.subTest(destination=destination):
                self.replay(no_full.replace(destination, "Exposure wake\n" + destination), "wake")

    def test_warmup_checkpoint_is_required_even_without_a_startup_wake(self):
        no_startup = TRIAL.replace("Exposure wake\nocclusion warmup", "occlusion warmup")
        self.replay(no_startup)
        self.replay(no_startup.replace("interval warmup ", "interval unknown "), "interval order")

    def test_first_presentation_uses_the_latest_sample_even_if_reported_late(self):
        # Sample 11 arrived at 1973098429119541. The accepted frame appeared at 1973098470196917.
        stale = "drawable value=10 presented_ns=1973098440000000\n"
        for position in ("accept partial", "interval hidden"):
            with self.subTest(position=position):
                self.replay(TRIAL.replace(position, stale + position), "stale first drawable partial")

    def test_stock_drawable_also_needs_the_latest_sample(self):
        name = "stock-meter-periodic.log"
        trace = (EVIDENCE / name).read_text()
        self.replay(trace.replace("drawable value=17 ", "drawable value=16 "),
                    "stale first drawable uncover", name)

    def test_a_later_receipt_cannot_confirm_an_earlier_current_drawable(self):
        # Same value as the receipt, different presentation.
        earlier = "drawable value=16 presented_ns=1973103320000000\n"
        self.replay(TRIAL.replace("interval uncover", earlier + "interval uncover"),
                    "unconfirmed first drawable uncover")

    def test_acceptance_must_match_the_first_drawable(self):
        self.replay(TRIAL.replace("accept partial value=11 current=11", "accept partial value=12 current=12"),
                    "unconfirmed first drawable partial")

    def test_presented_time_can_be_reported_after_the_receipt(self):
        first = "drawable value=11 presented_ns=1973098470196917\n"
        self.replay(TRIAL.replace(first, "").replace("interval hidden", first + "interval hidden"))


if __name__ == "__main__":
    unittest.main()
