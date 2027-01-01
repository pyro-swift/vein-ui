"""Replay saved Linux receipts without a display."""
import json
import unittest
from copy import deepcopy
from pathlib import Path

from run_fixture import HIDDEN, check_hidden, check_owned_compositor

REPORT = Path(__file__).resolve().parents[2] / "evidence/linux-rest-143/hidden/native_report.json"


class HiddenReceiptTests(unittest.TestCase):
    def test_restore(self):
        trials = [m for m in json.loads(REPORT.read_text())["modes"] if m["mode"] == HIDDEN]
        self.assertEqual([m["trial"] for m in trials], [1, 2, 3])
        for trial in trials:
            self.assertEqual(trial["exit"], 0)
            check_owned_compositor(trial["compositor"])
            check_hidden(trial)
            for group, changes in (
                ("rows", dict(surface=999, serial=1, clock_id=2, raw_presented=True,
                              raw_discarded=1, buffer_released=False, invalidated=True,
                              geometry_gen=1, feedback_id=0, cpu_packet_checked=False)),
                ("hidden", dict(held=0, retained=0, restored=0, scale=True, latency_ns=0)),
            ):
                for key, value in changes.items():
                    bad = deepcopy(trial)
                    bad[group][-1][key] = value
                    with self.subTest(key=key), self.assertRaises(AssertionError):
                        check_hidden(bad)


if __name__ == "__main__":
    unittest.main()
