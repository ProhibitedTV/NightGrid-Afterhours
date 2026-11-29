import hashlib
import json
from pathlib import Path
import tempfile
import unittest

from tools.lighting.automation.prepare_pilot import PROFILES, prepare


class LightingBakeStageTests(unittest.TestCase):
    def test_profiles_stage_real_sources_without_a_previous_atlas(self):
        with tempfile.TemporaryDirectory() as scratch:
            for profile, (scene, node, receivers, probes) in PROFILES.items():
                with self.subTest(profile=profile):
                    output = Path(scratch) / profile
                    prepare(output, profile)
                    metadata = json.loads((output / "inputs.json").read_text("utf-8"))
                    self.assertEqual(metadata["scene"], scene)
                    self.assertEqual(metadata["gi_node"], node)
                    self.assertEqual(metadata["receivers"], receivers)
                    self.assertEqual(metadata["probes"], probes)
                    source = (output / scene).read_bytes()
                    self.assertNotIn(b"LightmapGIData", source)
                    self.assertNotIn(b"light_data =", source)
                    self.assertEqual(hashlib.sha256(source).hexdigest(), metadata["unbaked_scene_sha256"])
                    self.assertFalse(list(output.rglob("*.lmbake")))
                    self.assertFalse(list(output.rglob("*.exr")))
                    for relative, digest in metadata["dependencies"].items():
                        self.assertEqual(hashlib.sha256((output / relative).read_bytes()).hexdigest(), digest)
                    with self.assertRaises(ValueError):
                        prepare(output, profile)

    def test_return_fixture_is_isolated_and_preserves_probe_count(self):
        with tempfile.TemporaryDirectory() as scratch:
            baseline = Path(scratch) / "baseline"
            candidate = Path(scratch) / "candidate"
            prepare(baseline, "synaxis-ground")
            prepare(candidate, "synaxis-ground", return_fixture=True)
            data = json.loads((candidate / "inputs.json").read_text("utf-8"))
            original = (baseline / data["scene"]).read_text("utf-8")
            variant = (candidate / data["scene"]).read_text("utf-8")
            self.assertNotIn("ReturnLuminaire", original)
            self.assertIn('name="ReturnLuminaire"', variant)
            self.assertIn("6.55, 3.294, 8.55)", variant)
            self.assertEqual(variant.count('parent="ReturnLuminaire"'), 5)
            self.assertEqual(variant.count('type="LightmapProbe"'), 7)
            self.assertEqual(data["receivers"], 16)
            self.assertEqual(data["experiment"], "return-fixture")
            self.assertEqual(hashlib.sha256((candidate / data["scene"]).read_bytes()).hexdigest(),
                             data["unbaked_scene_sha256"])
            with self.assertRaises(ValueError):
                prepare(Path(scratch) / "invalid", "reception", return_fixture=True)
