"""Small contract tests; the game/renderer fixture is exercised separately."""
import unittest
from copy import deepcopy

from review_multibounce_ao import compare


def capture(mode: str, fixture: bool = False) -> dict:
    return {"mode": mode, "startup_setting": mode == "on", "headless_fixture_only": fixture,
            "scene": "brickwater", "camera": [1.0, 2.0, 3.0], "hour": 22.1, "auto_exposure": False,
            "ssao": True, "sha256": mode, "driver": "vulkan"}


class MatchedEvidenceTests(unittest.TestCase):
    def test_matched_toggle(self) -> None:
        self.assertTrue(compare(capture("off"), capture("on"), False))

    def test_same_frame_is_observation_not_success_claim(self) -> None:
        before, after = capture("off"), capture("on")
        after["sha256"] = before["sha256"]
        self.assertFalse(compare(before, after, False))

    def test_pose_or_exposure_difference_is_rejected(self) -> None:
        for field, value in (("camera", [3.0, 2.0, 1.0]), ("hour", 12.0), ("auto_exposure", True), ("driver", "opengl3")):
            with self.subTest(field=field):
                after = deepcopy(capture("on"))
                after[field] = value
                with self.assertRaisesRegex(ValueError, field):
                    compare(capture("off"), after, False)

    def test_headless_observes_controls_without_visual_claim(self) -> None:
        self.assertIsNone(compare(capture("off", fixture=True), capture("on", fixture=True), True))


if __name__ == "__main__":
    unittest.main()
