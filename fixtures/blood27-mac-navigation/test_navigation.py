"""Offline acceptance checks. The ordinary field control lacks navigation evidence."""
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
EVIDENCE = HERE.parents[1] / "evidence"
INITIAL = (EVIDENCE / "blood27-mac-navigation/initial.txt").read_text()


class NavigationTest(unittest.TestCase):
    def verify(self, log, *, valid=False):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "trace.txt"
            path.write_text(log)
            cmd = [sys.executable, str(HERE / "check.py"), str(path)]
            result = subprocess.run(cmd, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0 if valid else 1, result.stdout + result.stderr)
        if not valid:
            self.assertIn("Incomplete or unexpected navigation trace", result.stderr)
            self.assertEqual(result.stdout, "")
        return result.stdout

    def test_fully_displayed_setup_refresh_does_not_count_as_target(self):
        self.verify(INITIAL, valid=True)

    def test_multiple_settled_startup_paints(self):
        log = (EVIDENCE / "blood27-mac-navigation/startup.txt").read_text()
        self.verify(log, valid=True)
        self.verify(re.sub(r"arm=\d+", "arm=1", log, count=1))
        self.verify(re.sub(r"ARM at=\d+", "KEY ts=1 code=48", log, count=1))

    def test_no_value_can_confirm_focus_only_during_empty_setup(self):
        current = (EVIDENCE / "blood27-mac-navigation/readback.txt").read_text()
        unavailable = "value=unavailable(.noValue)"
        self.assertNotIn("value=[]", self.verify(current, valid=True))
        self.verify(current.replace(unavailable, "value=unavailable(.cannotComplete)", 1))
        self.verify(current.replace("value=[W]", unavailable, 1))
        self.verify(current.replace("value=[Worker]", unavailable, 1))

    def test_initial_post_establishes_the_clock_origin(self):
        self.verify(INITIAL.replace("ms=0 ", "ms=1 ", 1))

    def test_field_replay_is_insufficient(self):
        self.verify((EVIDENCE / "blood27-mac-field-route/6d705c2/control.txt").read_text())

    def test_one_complete_pair_with_no_reused_child(self):
        first, second = INITIAL.split("BEGIN outline")
        self.verify(first)
        self.verify(first + first.replace("ordinary", "outline"))
        self.verify(first + "BEGIN outline" + second.rsplit("DISPLAY ", 1)[0])

    def test_each_source_must_be_inside_its_own_refresh(self):
        matches = re.findall(r"ARM at=(\d+)\nKEY ts=(\d+) code=\d+\n.*DENY .*\n.*DISPLAY presented=(\d+)", INITIAL)
        self.assertEqual(len(matches), 6)
        for arm, key, display in matches:
            with self.subTest(key=key):
                # Retain the same decision timestamp as the altered source.
                self.verify(INITIAL.replace(key, arm))
                self.verify(INITIAL.replace(key, display))
                self.verify(INITIAL.replace(f"arm={arm}", f"arm={key}"))
                self.verify(INITIAL.replace(f"t={key} ", f"t={display} "))

    def test_receipt_controls_and_unexpected_delivery(self):
        for source, bad in (
            ("tick=3", "tick=4"),
            ("REFRESH len=6 rev=7", "REFRESH len=6 rev=6"),
            ("DENY kind=7", "ROUTE kind=7"),
            ("pending=true", "pending=false"),
            ("identity=true", "identity=false"),
            ("focused=true", "focused=false"),
            ("DENY kind=7", "ARM at=1\nDENY kind=7"),
            ("focused=true", "focused=true\nEDIT len=1 expected=false dropped=false"),
            ("ROUTE kind=7", "ROUTE kind=16"),
            ("byte=87 done=", "byte=88 done="),
            ("POP len=1 byte=111", "POP len=1 byte=114"),
            ("EDITOR search=true len=8", "EDITOR search=false len=8"),
            ("EDIT len=8", "EDIT len=8 expected=false dropped=false\nEDIT len=8"),
            ("QUERY len=8", "QUERY len=7"),
        ):
            with self.subTest(bad=bad):
                self.assertIn(source, INITIAL)
                self.verify(INITIAL.replace(source, bad, 1))

    def test_independent_producer_focus_direction_edit_and_action_count(self):
        for source, bad in (
            ("BEFORE AXButton [Dark mode]", "BEFORE AXButton [Process exam]"),
            ("BEFORE AXTextField", "BEFORE AXButton"),
            ("after=AXButton [Clear]", "after=AXButton [Dark mode]"),
            ("POST code=48 shift=true", "POST code=48 shift=false"),
            ("POST code=49 shift=false", "POST code=49 shift=true"),
            ("value=[Worker]", "value=[Worke]"),
            ("value=[Worker0 ]", "value=[Worker 0]"),
            ("Confirmed 0", "Confirmed 1"),
        ):
            with self.subTest(bad=bad):
                self.assertIn(source, INITIAL)
                self.verify(INITIAL.replace(source, bad))


if __name__ == "__main__":
    unittest.main()
