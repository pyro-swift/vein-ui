"""Exercise the E01 checker offline, without launching a native child."""
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest


HERE = Path(__file__).resolve().parent
CAPTURE = (HERE.parents[1] / "evidence/blood27-mac-field-route/overlap.txt").read_text()


# Synthetic successful delivery. Replace the refusal with one edit on display,
# then expect the eighth edit from the final zero. Never write to the capture.
SECOND_R = ("exam: EDIT len=6 expected=true dropped=false\n"
            "exam: QUERY len=6 rev=7 tick=3 complete=false target=false\n")
SPACE = ("exam: EDIT len=7 expected=true dropped=false\n"
         "exam: QUERY len=7 rev=8 tick=3 complete=false target=false\n")


def successful_delivery():
    log = CAPTURE.replace("match false read Worke 0", "match true read Worker 0")
    log = re.sub(r"DENY kind=16 t=(\d+).*\n(POP .*\n.* DISPLAY .*\n)",
                 r"ROUTE kind=16 t=\1 presented=0\n\2" + SECOND_R, log)
    log = re.sub(r".* EDIT len=6 expected=false .*\n.* QUERY .*\n", SPACE, log)
    return (log.replace("EDIT len=7 expected=false dropped=true", "EDIT len=8 expected=true dropped=false")
            .replace("QUERY len=7 rev=8 tick=3 complete=false target=true",
                     "QUERY len=8 rev=9 tick=3 complete=true target=false")
            .replace("REFRESH len=7 rev=8", "REFRESH len=8 rev=9"))


def synchronized_pair(control=False):
    """A focused child settles an empty refresh, then defers the sixth commit."""
    events = []
    for t in range(10, 60, 10):
        events += [f"KEY ts={t} code=48", f"ROUTE kind=7 t={t} presented=5"]
    events += ["REFRESH len=0 rev=1 tick=3", "ARM at=60", "DISPLAY presented=70 now=71 arm=60"]
    display = 70
    for n, (char, code) in enumerate(zip("Worker 0", (13, 31, 15, 40, 14, 15, 49, 29)), 1):
        t = 100 * n
        if n == 6:
            events += ["REFRESH len=5 rev=6 tick=4", "ARM at=590"]
        events.append(f"KEY ts={t} code={code}")
        if char == " ":
            events.append(f"ROUTE kind=7 t={t} presented={display}")
        else:
            events.append(f"INSERT ts={t+1} len=1 accepted=1 composed=0 byte={ord(char)} done={t+2}")
            if n == 6:
                if control:
                    events += ["DENY kind=16 t=601 presented=0 identity=true pending=true focused=true",
                               "POP len=1 byte=114"]
                events.append("DISPLAY presented=610 now=615 arm=590")
                display = 610
                if control:
                    continue
            events += [f"ROUTE kind=16 t={t+1} presented={display}", f"POP len=1 byte={ord(char)}"]
        if control and n > 6:
            n -= 1
            prefix = f"len={n} expected=false dropped=true"
        else:
            prefix = f"len={n} expected=true dropped={'true' if n < 6 else 'false'}"
        events += [f"EDITOR search=true {prefix}", f"EDIT {prefix}",
                   f"QUERY {prefix} rev={n+1} tick={3 if n < 6 else 4}"]
    result = "false read Worke 0" if control else "true read Worker 0"
    return "".join(f"result {profile} 120 0 [0, 120, 240, 360, 480, 940, 1060, 1180] match {result}\n"
                   + "\n".join(events) + "\n" for profile in ("ordinary", "outline"))


class OverlapTest(unittest.TestCase):
    def check(self, log, *, baseline=False, valid=False, synchronized=False):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "trace.txt"
            path.write_text(log)
            command = [sys.executable, str(HERE / "check-overlap.py"), str(path)]
            if baseline:
                command.append("--baseline")
            if synchronized:
                command.append("--synchronized")
            result = subprocess.run(command, text=True, capture_output=True)
        self.assertEqual(result.returncode, 0 if valid else 1, result.stdout + result.stderr)
        if not valid:
            self.assertIn("Incomplete or unexpected E01 trace", result.stderr)

    def test_synchronized_delivery(self):
        self.check(synchronized_pair(), synchronized=True, valid=True)

    def test_synchronized_control(self):
        self.check(synchronized_pair(control=True), synchronized=True, baseline=True, valid=True)
        self.check(synchronized_pair(control=True), synchronized=True)
        self.check(synchronized_pair(), synchronized=True, baseline=True)

    def test_prefix_must_follow_the_completed_empty_refresh(self):
        self.check(synchronized_pair().replace("REFRESH len=0", "REFRESH len=2", 1), synchronized=True)

    def test_the_next_tick_must_be_the_target(self):
        self.check(synchronized_pair().replace("tick=4", "tick=6", 1), synchronized=True)

    def test_synchronized_transaction(self):
        for source, bad in (
            ("byte=87 done=102", "byte=111 done=102"),
            ("POP len=1 byte=111", "POP len=1 byte=87"),
            ("KEY ts=600", "KEY ts=300"),
            ("KEY ts=600", "KEY ts=589"),
            ("done=602", "done=600"),
            ("done=602", "done=610"),
            ("arm=590", "arm=589"),
            ("t=601 presented=610", "t=610 presented=610"),
            ("t=601 presented=610", "t=601 presented=0"),
            ("EDITOR search=true", "EDITOR search=false"),
            ("QUERY len=2 expected=true", "QUERY len=2 expected=false"),
            ("EDIT len=6 expected=true dropped=false", "EDIT len=6 expected=true dropped=false\nEDIT len=6 expected=true dropped=false"),
            ("0, 120, 240", "0, 120"),
            ("0, 120, 240", "0, 120, 120"),
            ("read Worker 0", "read Worke 0"),
        ):
            with self.subTest(bad=bad):
                log = synchronized_pair().replace(source, bad, 1)
                self.assertNotEqual(log, synchronized_pair())
                self.check(log, synchronized=True)

    def test_recorded_refusal(self):
        self.check(CAPTURE, baseline=True, valid=True)
        self.check(CAPTURE)

    def test_replacement_arm_before_display(self):
        self.check(re.sub(r"(DENY .*\nPOP .*\n)", r"\1runner: ARM at=1\n", CAPTURE, count=1),
                   baseline=True)

    def test_replacement_arm_before_insert(self):
        log = re.sub(r"(.* REFRESH len=5 .*\n.* ARM .*\n)(KEY .*\n)",
                     r"\2\1runner: ARM at=1\n", CAPTURE, count=1)
        self.check(log, baseline=True)

    def test_deferred_delivery(self):
        self.check(successful_delivery(), valid=True)

    def test_deferred_admission_after_display(self):
        log = re.sub(r"(.* ROUTE kind=16 t=\d+ presented=)0(\nPOP .*\n)(.* DISPLAY presented=(\d+) .*\n)",
                     r"\3\1\4\2", successful_delivery(), count=1)
        self.assertNotEqual(log, successful_delivery())
        self.check(log, valid=True)

    def test_missing_fifo_payload(self):
        self.check(successful_delivery().replace("POP len=1 fixture_r=1\n", "", 1))

    def test_space_admission_must_reference_its_own_key(self):
        self.check(re.sub(r"ROUTE kind=7 t=\d+( .*\n)" + SPACE, r"ROUTE kind=7 t=1\1" + SPACE,
                          successful_delivery(), count=1))

    def test_early_edit_while_receipt_is_pending(self):
        log = successful_delivery()
        self.check(re.sub(r"(.* DISPLAY .*\n)" + SECOND_R, SECOND_R + r"\1", log, count=1))

    def test_space_must_also_wait_for_the_display_after_refusal(self):
        log = re.sub(r"(.* DISPLAY .*\n)(KEY .*\n.* ROUTE kind=7 .*\n.* EDIT len=6 .*\n.* QUERY .*\n)",
                     r"\2\1", CAPTURE, count=1)
        self.check(log, baseline=True)

    def test_wrong_edit_of_the_right_length(self):
        self.check(successful_delivery().replace("EDIT len=6 expected=true dropped=false",
                                                 "EDIT len=6 expected=false dropped=true", 1))

    def test_refusal_must_not_claim_the_space_edit_before_space(self):
        log = re.sub(r"(KEY .*\n.* ROUTE kind=7 .*\n)(.* EDIT len=6 .*\n.* QUERY .*\n)",
                     r"\2\1", CAPTURE, count=1)
        self.check(log, baseline=True)

    def test_last_key_cannot_claim_two_callbacks(self):
        log = re.sub(SPACE + r"((?:.*\n)*?POP len=1 fixture_r=0\n)", r"\1" + SPACE,
                     successful_delivery(), count=1)
        self.check(log)

    def test_missing_overlap(self):
        self.check(re.sub(r"(REFRESH len=5 .*\n.* ARM at=)\d+", r"\g<1>9999999999999999",
                          successful_delivery(), count=1))


if __name__ == "__main__":
    unittest.main()
