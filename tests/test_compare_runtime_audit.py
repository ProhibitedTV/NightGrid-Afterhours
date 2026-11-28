"""Ensure line moves do not generate new hot-path review candidates."""
import sys
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from compare_runtime_audit import compare, summary


class CompareTest(unittest.TestCase):
    def test_delta(self):
        row = {"path": "scripts/world.gd", "function": "_process",
               "category": "allocation", "line": 4, "matches": 2}
        before = {"frame_callback_cost_candidates": [row]}
        after = {"frame_callback_cost_candidates": [dict(row, line=99, matches=3)]}
        added, removed = compare(before, after)
        self.assertEqual(sum(added.values()), 1)
        self.assertFalse(removed)
        self.assertFalse(compare(before, {"frame_callback_cost_candidates": [dict(row, line=99)]})[0])
        self.assertIn("Increased candidate occurrences: **1**", summary(before, after))

    def test_helpers_and_removed(self):
        row = {"path": "scripts/world.gd", "entry": "_physics_process",
               "function": "helper", "category": "resource load", "matches": 1}
        before = {"frame_helper_cost_candidates": [row]}
        added, removed = compare(before, {})
        self.assertFalse(added)
        self.assertEqual(sum(removed.values()), 1)


if __name__ == "__main__":
    unittest.main()
