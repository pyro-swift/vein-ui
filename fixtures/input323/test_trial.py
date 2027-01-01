import unittest
from trial import classify


class Trial(unittest.TestCase):
    def test_only_one_insertion_during_refresh(self):
        for value, expected in [("", "lost"), ("x", "once"), ("xx", "duplicate")]:
            self.assertEqual(classify("x", value, 10, 11, 12), expected)
        self.assertEqual(classify("x", "x", 10, 13, 12), "missed")

    def test_old_action_does_not_activate_replacement(self):
        from trial import outcome
        raw = """START 10
MARK 10.1 102
BEGIN 11
POST 11.001 49 0
POST 11.002 49 1
MARK 11.003 13
EVENT 11.004 49 0
EVENT 11.005 49 1
SECOND 12
RESULT 0 0 1 0 0 []
EXIT 0"""
        self.assertEqual(outcome("bd3", raw), "redirected")
        self.assertEqual(outcome("bd3", raw.replace("POST", "SKIP")), "inconclusive")

    def test_unobserved_dispatch_is_not_display_evidence(self):
        from trial import delivery
        self.assertEqual(delivery("POST 1 7 0\nPOST 2 7 1"), "unobserved")
        self.assertEqual(delivery("POST 1 7 0\nPOST 2 7 1\nEVENT 3 7 1\nEVENT 4 7 0"), "mismatch")
        self.assertEqual(delivery("POST 1 7 0\nPOST 2 7 1\nEVENT 3 7 0\nEVENT 4 7 1"), "ordered")

    def test_reordering_changes_fresh_forward_destination(self):
        from trial import outcome
        raw = """START 10
MARK 10.1 101
BEGIN 11
MARK 11.003 11
POST 11.25 48 0
POST 11.26 48 1
MARK 11.3 103
SECOND 12
RESULT 0 0 0 0 0 []
EXIT 0"""
        self.assertEqual(outcome("ta1", raw), "new-chain")
        self.assertEqual(outcome("ta1", raw.replace("103", "102")), "old-chain")

    def test_partial_suite_is_not_a_comparison(self):
        from trial import complete
        self.assertFalse(complete({"blood-xd0": "RESULT 0 0 0 1 0 [x]"}))

    def test_explicit_button_arm_cannot_substitute_for_the_default(self):
        from trial import complete
        explicit = {"rune-" + key for key in
                    "tb0 sb0 eb0 td0 sd0 ed0 ta0 sa0 ea0 td1 sd1 bd3 ed3 ta1 sa1".split()}
        self.assertTrue(complete(explicit, explicit_buttons=True))
        self.assertFalse(complete(explicit))
