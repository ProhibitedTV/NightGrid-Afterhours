"""Check that the urban survey does not pair incompatible shots or hide hitches."""
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools" / "qa"))
import urban_compare as survey


class UrbanReviewTests(unittest.TestCase):
    def test_scopes(self):
        city = set(survey.shots("campaign"))
        towns = set(survey.shots("regional"))
        self.assertEqual((len(city), len(towns)), (76, 54))
        self.assertEqual(len([f for f in city if f.endswith("-interior.jpg")]), 8)
        self.assertFalse(any("interior" in f for f in towns))
        self.assertEqual(len([f for f in towns if f.endswith("-display.jpg")]), 6)
        self.assertIn("exchange-curb-wet.jpg", city)

    def test_moved_lens_and_different_script_rejected(self):
        def data(fov, digest="a"):
            return (dict(revision="main", script_sha256=digest),
                    {**dict.fromkeys(survey.SETTINGS, True), "ready_ms": 12,
                     "shots": {f: {"fov": fov} for f in survey.shots("campaign")}})
        with patch.object(survey, "inspect_shots"):
            for candidate, error in ((data(60), "Unmatched camera"), (data(56, "b"), "Different capture")):
                with patch.object(survey, "metadata", side_effect=[data(56), candidate]):
                    with self.assertRaisesRegex(ValueError, error):
                        survey.compare([Path("a"), Path("b")], "campaign", "views", None)

    def test_nearest_rank_preserves_spike_and_unfocused_frames(self):
        frame = dict(x=0, z=0, draws=100, static_bytes=1024, video_bytes=2048, render_cpu_ms=4,
                     gpu_ms=0, pipelines=0, focus=1, wall_ms=12)
        trace = [frame] * 99 + [{**frame, "focus": 0, "wall_ms": 114}]
        stages = [dict(stream_stage_steps=1, stream_build_ms=7)]
        lap = dict(frames=100, distance_m=127, weather="rain", film=.74)
        with patch.object(survey, "rows", side_effect=[trace, stages]):
            result = survey.metrics(Path("."), "campaign", {"lap0": lap}, 0)
        self.assertEqual(result["wall_ms"], [12, 12, 12, 114])
        self.assertEqual(result["over_33.33_ms"], 1)
        self.assertEqual(result["unfocused"], 1)
        self.assertIsNone(result["gpu_ms"])

    def test_short_route_rejected(self):
        lap = dict(frames=120, distance_m=12, weather="rain", film=.74)
        with patch.object(survey, "rows", return_value=[dict(wall_ms=12)] * 120):
            with self.assertRaisesRegex(ValueError, "Incomplete drive"):
                survey.metrics(Path("."), "regional", {"lap0": lap}, 0)


if __name__ == "__main__":
    unittest.main()
