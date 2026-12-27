"""Deterministic receipt checks only; no Wayland, GPU, or user data."""
import unittest
from run_fixture import check_scratch_gauge, check_owned_compositor

class ScratchReceiptTests(unittest.TestCase):
    def setUp(self):
        self.rows = [{"surface": 42, "width": 240, "height": 180},
                     {"surface": 42, "width": 200, "height": 160}]
        self.mapping = {"owner": 42, "peak_mapped_bytes": 300800}
        self.gauge = {"owner": 42, "before_disconnect_bytes": 0, "bytes": 0,
                      "peak_bytes": 172800, "acquired": 2, "released": 2,
                      "valid": True, "balanced": True}

    def test_distinct_peak_not_sum(self):
        check_scratch_gauge(self.rows, self.gauge, self.mapping)
        for key, value in [("peak_bytes", 300800), ("bytes", 1),
                           ("before_disconnect_bytes", 1), ("owner", 43),
                           ("acquired", 1), ("released", 1), ("released", True),
                           ("valid", False), ("balanced", False)]:
            with self.subTest(key=key, value=value), self.assertRaises(AssertionError):
                check_scratch_gauge(self.rows, {**self.gauge, key: value}, self.mapping)

    def test_missing_or_foreign_evidence(self):
        for gauge in [None, {}, {**self.gauge, "unknown": 0}]:
            with self.assertRaises(AssertionError):
                check_scratch_gauge(self.rows, gauge, self.mapping)
        with self.assertRaises(AssertionError):
            check_scratch_gauge(self.rows, self.gauge, {"owner": 43})
        with self.assertRaises(AssertionError):
            check_scratch_gauge([self.rows[0], {**self.rows[1], "surface": 43}], self.gauge, self.mapping)

class OwnedCompositorTests(unittest.TestCase):
    def test_failed_or_manually_cleaned_compositor_never_passes(self):
        clean={"weston_exit":0,"socket_removed":True,"owned_process_group_gone":True}
        check_owned_compositor(clean)
        for failed in ({"weston_exit":-11},{"socket_removed":False,"manual_owned_socket_cleanup":True},
                       {"owned_process_group_gone":False}):
            with self.subTest(failed=failed), self.assertRaises(AssertionError):
                check_owned_compositor({**clean,**failed})


if __name__ == "__main__":
    unittest.main()
