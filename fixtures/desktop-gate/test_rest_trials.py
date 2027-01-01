import unittest
from unittest.mock import patch

from soak_runner import sample_footprint
from check_restore_timing import verify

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

    @patch("soak_runner.subprocess.run")
    def test_absent_gpu_categories_are_unknown_but_observed_zero_is_valid(self, run):
        run.return_value.returncode = 0
        run.return_value.stdout = "Footprint: 8 MB\n1 MB 2 MB 3 MB 4 Other"
        sample = sample_footprint(1)
        self.assertEqual(sample["footprint_bytes"], 8 * 1024**2)
        for kind in ("dirty", "clean", "reclaimable"):
            self.assertIsNone(sample[f"uma_gpu_{kind}_bytes"])
        run.return_value.stdout += "\n0 B 2 KB 0 B 1 IOSurface"
        sample = sample_footprint(1)
        self.assertEqual(sample["uma_gpu_dirty_bytes"], 0)
        self.assertEqual(sample["uma_gpu_clean_bytes"], 2048)

    def test_missing_samples_cannot_qualify_even_if_matched_counts_agree(self):
        summary = summarize_lane("metal", self.rows)
        self.assertEqual(summary["policy_decision"], "CANDIDATES_RETAIN_DEFAULT")
        self.assertEqual(summary["matched_candidates"], ["idle_2s", "idle_10s"])
        for row in self.rows[::3]:
            row["phases"]["visible_idle"]["rusage"] = None
        self.assertEqual(summarize_lane("metal", self.rows)["policy_decision"], "NO_GO_RETAIN_DEFAULT")

    def test_each_pair_must_meet_both_limits_and_restore_on_time(self):
        self.rows[3]["phases"]["visible_idle"]["rusage"]["phys_footprint_bytes"] = 9_100_000
        self.assertEqual(summarize_lane("metal", self.rows)["matched_candidates"], ["idle_10s"])
        self.rows[6]["restore_ns"] = 100_000_001
        self.assertEqual(summarize_lane("metal", self.rows)["matched_candidates"], [])
        self.rows[6]["restore_ns"] = 100_000_000
        self.rows[1]["phases"]["visible_idle"]["rusage"]["phys_footprint_bytes"] = 100_000_000
        self.rows[7]["phases"]["visible_idle"]["rusage"]["phys_footprint_bytes"] = 98_000_000
        self.assertEqual(summarize_lane("metal", self.rows)["matched_candidates"], [])

    def test_timing_evidence_requires_matched_arms_routes_and_exact_totals(self):
        lines = []
        for short in ("false", "true", "true", "false", "false", "true"):
            lines.extend([
                f"REST_TIMING short_wait={short} resume_ns=1 earlier_ns=4 retry_wait_ns=2 "
                "drain_ns=1 commit_ns=3 submit_ns=2 confirm_ns=5 total_ns=16",
                "REST_PHASE phase=restored idle_ms=0 restore_ns=16 preserved=1",
                "REST_ROUTES_OK hidden=closed pending=closed stale=refused fresh=committed cursor=current",
                "REST_TRIAL_OK restore_ns=16 leaked=0 warm_delta=0",
            ])
        self.assertEqual(len(verify(lines)), 6)
        text = "\n".join(lines)
        for field, invalid in (("short_wait=false", "short_wait=true"), ("total_ns=16", "total_ns=15"),
                               ("retry_wait_ns=2", "retry_wait_ns=5"), ("leaked=0", "leaked=1"),
                               ("preserved=1", "preserved=0"), ("leaked=0", "leaked=1 leaked=0"),
                               ("REST_ROUTES_OK", "MISSING"), ("restore_ns=16", "restore_ns=10")):
            with self.subTest(field=field), self.assertRaises(ValueError):
                verify(text.replace(field, invalid, 1).splitlines())
        with self.assertRaises(ValueError):
            verify(lines[:-4])

    def test_single_pair_cannot_qualify(self):
        self.assertEqual(summarize_lane("metal", self.rows[::3])["policy_decision"], "NO_GO_RETAIN_DEFAULT")

    def test_incomplete_or_regressing_wake_counters_are_unknown(self):
        for row in self.rows:
            row["phases"]["active"]["rusage"]["interrupt_wakeups"] = 12
            row["phases"]["restored"]["rusage"]["interrupt_wakeups"] = 17
        def baseline():
            return summarize_lane("metal", self.rows)["arms"]["baseline"]
        self.assertEqual(baseline()["interrupt_wakeups_median"], 5)
        self.assertIsNone(baseline()["package_idle_wakeups_median"])
        self.rows[0]["phases"]["restored"]["rusage"]["interrupt_wakeups"] = 1
        self.assertIsNone(baseline()["interrupt_wakeups_median"])

    def test_trim_counter_alone_cannot_qualify(self):
        for row in self.rows:
            row["phases"]["visible_idle"]["line"]["transient_active"] = 2
        summary = summarize_lane("metal", self.rows)
        self.assertEqual(summary["policy_decision"], "NO_GO_RETAIN_DEFAULT")
        self.assertIsNone(summary["arms"]["baseline"]["phases"]["restored"]["transient_lease_count_median"])

    def test_cpu_writer_trim_preserves_the_image_and_storage_lower_bound(self):
        for row in self.rows:
            row["phases"]["active"]["line"].update(cpu_ctx_bytes="500", cpu_img_bytes="500")
            row["phases"]["visible_idle"]["line"].update(cpu_ctx_bytes="0", cpu_img_bytes="500", preserved="1")
        def candidate():
            return summarize_lane("cpu", self.rows)["arms"]["idle_2s"]
        self.assertEqual(candidate()["visible_idle_trimmed_reps"], 3)
        self.assertEqual(candidate()["phases"]["visible_idle"]["cpu_backing_lower_bound_bytes_median"], 500)
        self.rows[3]["phases"]["visible_idle"]["line"]["cpu_img_bytes"] = "0"
        self.assertEqual(candidate()["visible_idle_trimmed_reps"], 2)
        self.rows[4]["phases"]["visible_idle"]["line"].pop("cpu_ctx_bytes")
        self.assertEqual(candidate()["visible_idle_trimmed_reps"], 1)

    def test_cpu_control_cannot_qualify_or_double_count_shared_storage(self):
        self.rows[0]["phases"]["active"]["line"].update(cpu_ctx_bytes=500, cpu_img_bytes=500)
        self.assertEqual(backing_measurement(self.rows[0], "active", "cpu"), 500)
        self.assertEqual(summarize_lane("cpu", self.rows)["policy_decision"], "NO_GO_RETAIN_DEFAULT")


if __name__ == "__main__":
    unittest.main()
