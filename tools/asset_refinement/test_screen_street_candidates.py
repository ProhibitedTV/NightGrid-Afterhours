"""Regression checks for the conservative design screen (no live scene needed)."""
import unittest

from screen_street_candidates import distance, screen, segment_hits_box


class StreetCandidateScreenTests(unittest.TestCase):
    def test_horizontal_vertical_and_endpoint_contacts(self):
        low, high = [2, 0, 2], [4, 3, 4]
        self.assertTrue(segment_hits_box([0, 3], [8, 3], low, high, 0))
        self.assertTrue(segment_hits_box([3, 0], [3, 2], low, high, 0))
        self.assertFalse(segment_hits_box([0, 3], [1, 3], low, high, 0))
        self.assertFalse(segment_hits_box([0, 0], [8, 0], low, high, 1))
        self.assertTrue(segment_hits_box([0, 0], [8, 0], low, high, 2))
        self.assertEqual(distance((4, 0), (0, 0), (2, 0)), 2)

    def test_screen_distinguishes_ground_overhead_and_protected_points(self):
        blocks = {str(i): {"boxes": {}, "unprojected_shapes": {}} for i in range(64)}
        blocks["0"] = {"boxes": {
            "wall": {"min_m": [3, 0, 1], "max_m": [4, 3, 2]},
            "curb": {"min_m": [3, 0, 1], "max_m": [4, 0.2, 2]},
            "overhead": {"min_m": [3, 5, 1], "max_m": [4, 6, 2]},
        }, "unprojected_shapes": {"CylinderShape3D": 1}}
        survey = {"schema": 1, "layout_version": 2, "streamed_block_collision": blocks,
                  "anchors_world_m": {"venue:p": [5, 1, 4], "service:far": [5, 1, 5.01]}}
        plan = {"nodes": {"a": [0, 0], "b": [10, 0]}, "edges": [
            {"id": "a|b", "class": "local", "a": "a", "b": "b", "paved_width_m": 4}]}
        result = screen(survey, plan)
        self.assertEqual(result["edges"][0]["streamed_boxes_near_pavement"], ["0/wall"])
        self.assertEqual(result["edges"][0]["anchors_near_pavement"], ["venue:p"])
        self.assertEqual(screen(survey, plan, 2)["edges"][0]["anchors_near_pavement"], ["venue:p"])
        self.assertEqual(result["unprojected_shapes"], {"CylinderShape3D": 1})
        with self.assertRaises(ValueError):
            screen({**survey, "layout_version": 3}, plan)
        with self.assertRaises(ValueError):
            screen(survey, plan, float("nan"))


if __name__ == "__main__":
    unittest.main()
