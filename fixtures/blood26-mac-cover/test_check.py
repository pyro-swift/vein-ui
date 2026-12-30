"""Replay the cover checker CLI on scratch copies of the recorded consumer traces."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


CHECK = Path(__file__).with_name("check.py")
EVIDENCE = CHECK.parents[2] / "evidence/blood26-mac-cover"
TRIAL = (EVIDENCE / "trial-periodic.log").read_text()
ARRIVAL = (EVIDENCE / "arrival/trial-periodic.log").read_text()


def timed_replay():
    # Worked example only. The captured log has no recovery receipt or AX timestamps.
    timings = {
        9: ("partial", 10, 11, 4, 85748, 1974499048631416, 1974499048683416),
        10: ("partial", 11, 11, 10, 115000, 1974499077883416, 1974499077983416),
        11: ("partial", 12, 12, 11, 620000, 1974499582883416, 1974499582983416),
        14: ("uncover", 16, 16, 12, 95323, 1974503980354833, 1974503980431833),
        15: ("uncover", 17, 17, 16, 140000, 1974504025031833, 1974504025131833),
        16: ("uncover", 18, 18, 17, 640000, 1974504525031833, 1974504525131833),
    }
    lines = []
    for line in ARRIVAL.splitlines():
        if line.startswith(("accept partial ", "accept uncover ")):
            continue
        serial = int(line.split("serial=")[1].split()[0]) if line.startswith("VEIN_FRAME ") else None
        if serial in timings:
            phase, value, current, previous, us, received, published = timings[serial]
            lines.append(f"accept {phase} value={value} current={current} previous_ax={previous} us={us} ns={received}")
            lines.append(line)
            lines.append(f"publish {phase} ax={value} ns={published}")
        else:
            lines.append(line)
    return "\n".join(lines) + "\n"


class CoverCheck(unittest.TestCase):
    def replay(self, text, error=None, name="trial-periodic.log", *, research=False):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / name
            path.write_text(text)
            options = ["--research"] if research else []
            result = subprocess.run([sys.executable, CHECK, *options, path], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0 if error is None else 1, result.stdout + result.stderr)
        if error:
            self.assertIn(error, result.stderr)
        return result.stdout

    def test_original_arrival_rejects_the_trial_and_does_not_prove_timely_recovery(self):
        self.replay(ARRIVAL, "stale partial at receipt")
        self.replay(ARRIVAL, "stale partial at receipt, missing timed catch-up", research=True)

    def test_immediate_confirmed_recovery_is_a_negative_research_result(self):
        trace = timed_replay()
        self.replay(trace, "stale partial at receipt")
        result = self.replay(trace, research=True)
        self.assertIn("RESEARCH ONLY", result)
        self.assertIn("REJECTED", result)
        self.assertIn("stale partial at receipt", result)
        self.assertIn("10 -> 11", result)
        self.assertNotIn("OK", result)

    def test_current_is_the_observed_sample_when_the_receipt_arrives(self):
        self.replay(ARRIVAL.replace("value=10 current=11", "value=10 current=10"), "wrong current partial")
        trace = timed_replay()
        sample = "sample partial value=11 ns=1974499048561208\n"
        for altered, reason in (
                (trace.replace("1974499048561208", "1974499048631416"), "arrival time"),
                (trace.replace("1974499048561208", "1974499048631417"), "arrival time"),
                (trace.replace(sample, "").replace("publish partial ax=10", sample + "publish partial ax=10"),
                 "wrong current partial"),
                (trace.replace("sample partial value=11", "sample partial value=12"), "sample sequence"),
                (trace.replace("sample partial value=11", "sample restored value=11"), "event phase"),
                (trace.replace("value=10 current=11", "value=10 current=12"), "wrong current partial")):
            with self.subTest(reason=reason):
                self.replay(altered, reason, research=True)

    def test_arrival_at_or_before_first_presentation_is_stale_even_in_research(self):
        for arrival in (1974499042701375, 1974499042701376):
            with self.subTest(arrival=arrival):
                trace = timed_replay().replace("1974499048561208", str(arrival))
                self.replay(trace, "stale first drawable partial", research=True)

    def test_recovery_requires_the_next_exact_frame_and_its_publication_before_200_ms(self):
        trace = timed_replay()
        for original, altered, reason in (
                ("serial=10 presented_ns=1974499067701292", "serial=10 presented_ns=1974499067701293",
                 "unconfirmed next drawable"),
                ("rev=11 serial=10", "rev=11 serial=9", "frame identity regressed"),
                ("drawable value=11 presented_ns=1974499067701292\n", "", "unmatched drawable"),
                ("accept partial value=11", "accept partial value=10", "unconfirmed next drawable"),
                ("accept partial value=11", "accept uncover value=11", "event phase"),
                ("us=115000 ns=1974499077883416", "us=200000 ns=1974499162883416", "invalid receipt time"),
                ("publish partial ax=11 ns=1974499077983416", "publish partial ax=11 ns=1974499162883416",
                 "late publication"),
                ("publish partial ax=11 ns=1974499077983416\n", "", "incomplete receipt sequence"),
                ("publish partial ax=10", "publish partial ax=11", "wrong AX publication"),
                ("publish partial ax=11", "publish partial ax=10", "wrong AX publication"),
                ("current=11 previous_ax=4", "current=11 previous_ax=10", "AX advanced early"),
                ("current=11 previous_ax=10", "current=11 previous_ax=11", "AX advanced early")):
            with self.subTest(original=original, altered=altered):
                self.replay(trace.replace(original, altered), reason, research=True)

    def test_trial_research_does_not_relax_focus_wake_or_coverage_requirements(self):
        trace = timed_replay()
        for original, altered, reason in (
                ("Closed covered key_changes=0", "Closed covered key_changes=1", "focus"),
                ("sibling=1 visible=1 exposed=1", "sibling=0 visible=1 exposed=1", "focus"),
                ("Exposure wake\nocclusion partial", "occlusion partial", "wake"),
                ("Exposure wake\nocclusion uncover", "occlusion uncover", "wake"),
                ("interval hidden", "Exposure wake\ninterval hidden", "wake"),
                ("interval resized", "publish resized ax=10 ns=1974498547032251\ninterval resized", "under cover"),
                ("width=350 value=8 ax=4", "width=350 value=8 ax=8", "AX changed under cover"),
                ("width=350 value=14 ax=12", "width=350 value=14 ax=14", "AX changed on hidden restore")):
            with self.subTest(original=original):
                self.replay(trace.replace(original, altered), reason, research=True)
        self.replay(TRIAL, "missing receipt times", research=True)

    def test_recovery_without_a_race_cannot_promote_the_trial(self):
        sample = "sample partial value=11 ns=1974499048561208\n"
        trace = timed_replay().replace(sample, "").replace("value=10 current=11", "value=10 current=10")
        trace = trace.replace("drawable value=11", "sample partial value=11 ns=1974499050000000\ndrawable value=11")
        self.replay(trace)
        result = self.replay(trace, research=True)
        self.assertIn("PRODUCTION REJECTED", result)
        self.assertIn("current on this run", result)

    @unittest.skipUnless(sys.platform == "darwin", "requires the Mac fixture driver")
    def test_meter_reports_the_receipt_nanosecond_at_a_half_tie(self):
        # Reproduce sample 16 with an exact double. The product ends in 750.5 ns.
        with tempfile.TemporaryDirectory() as tmp:
            meter = Path(tmp) / "meter"
            subprocess.run(["xcrun", "clang", "-std=c23", "-fobjc-arc", "-Wl,-dead_strip",
                            "-framework", "AppKit", "-framework", "QuartzCore", "-framework", "Metal",
                            CHECK.with_name("driver.m"), "-x", "c", "-", "-o", meter],
                           check=True, text=True, input="""
#include <stdint.h>
extern void cover_result(double time, uint64_t value);
int main(void) {
    cover_result(0x1.e1f49c175ee9cp+20, 16);
}
""")
            result = subprocess.run([meter], capture_output=True, text=True, check=True)
        self.assertEqual(result.stderr, "drawable value=16 presented_ns=1974089755705751\n")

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
        # The first receipt is at 1973103336858667. Even one ns earlier is a different presentation.
        for ns in (1973103320000000, 1973103336858666):
            with self.subTest(ns=ns):
                earlier = f"drawable value=16 presented_ns={ns}\n"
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
