import unittest

from rest_trials import ARMS, backing_measurement, summarize_lane


class RestTrialTests(unittest.TestCase):
    def setUp(self):
        self.rows = []
        for arm, threshold in ARMS:
            for _ in range(3):
                phases = {
                    phase: {"line": {}, "rusage": {"phys_footprint_bytes": 5_000_000 if threshold else 10_000_000}}
                    for phase in ("active", "visible_idle", "hidden", "restored")
                }
                phases["active"]["line"]["transient_active"] = 2
                phases["visible_idle"]["line"].update(visible_idle_trims=int(bool(threshold)),
                                                      transient_active=1 if threshold else 2)
                self.rows.append(dict(arm=arm, ok=True, phases=phases, restore_ns=1, cpu_pct=None))

    def test_missing_samples_cannot_qualify_even_if_matched_counts_agree(self):
        self.assertEqual(summarize_lane("metal", self.rows)["policy_decision"], "ADOPT_IDLE_2S")
        for row in self.rows[::3]:
            row["phases"]["visible_idle"]["rusage"] = None
        self.assertEqual(summarize_lane("metal", self.rows)["policy_decision"], "NO_GO_RETAIN_DEFAULT")

    def test_trim_counter_alone_cannot_qualify(self):
        for row in self.rows:
            row["phases"]["visible_idle"]["line"]["transient_active"] = 2
        summary = summarize_lane("metal", self.rows)
        self.assertEqual(summary["policy_decision"], "NO_GO_RETAIN_DEFAULT")
        self.assertIsNone(summary["arms"]["baseline"]["phases"]["restored"]["transient_lease_count_median"])

    def test_cpu_control_cannot_qualify_or_double_count_shared_storage(self):
        self.rows[0]["phases"]["active"]["line"].update(cpu_ctx_bytes=500, cpu_img_bytes=500)
        self.assertEqual(backing_measurement(self.rows[0], "active", "cpu"), 500)
        self.assertEqual(summarize_lane("cpu", self.rows)["policy_decision"], "NO_GO_RETAIN_DEFAULT")


if __name__ == "__main__":
    unittest.main()
