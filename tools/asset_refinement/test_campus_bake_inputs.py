import sys
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"lighting/automation"))
from prepare_campus import campus_scene, fixture_datums, PROBES, ROOT, TARGETED_FIXTURES

class CampusBakeInputs(unittest.TestCase):
    def test_matched_runtime_fixture_inventory(self):
        poses,turns=fixture_datums((ROOT/"scripts/synaxis_campus_lighting.gd").read_text())
        self.assertEqual(len(poses),15)
        self.assertEqual(turns,{10,11,12})
        source=(ROOT/"scenes/synaxis/ground_envelope.tscn").read_text()
        result=campus_scene(source,poses,turns)
        self.assertIn("ground_envelope_campus_candidate.glb",result)
        self.assertIn("normal_scale = 0.075",result)
        self.assertEqual(result.count('instance=ExtResource("2")'),16)
        self.assertEqual(result.count('type="LightmapProbe"'),14)
        self.assertEqual(len(PROBES),7)
        self.assertIn("0, 0, -1, 0, 1, 0, 1, 0, 0, 15.5, 3.294, 10.0",result)
    def test_targeted_trial_retains_probe_and_original_fixture_datums(self):
        poses,turns=fixture_datums((ROOT/"scripts/synaxis_campus_lighting.gd").read_text())
        source=(ROOT/"scenes/synaxis/ground_envelope.tscn").read_text()
        result=campus_scene(source,poses+TARGETED_FIXTURES,turns)
        self.assertEqual(result.count('instance=ExtResource("2")'),21)
        self.assertEqual(result.count('type="LightmapProbe"'),14)
        self.assertEqual(len(TARGETED_FIXTURES),5)
        for i,(x,y,z) in enumerate(TARGETED_FIXTURES,15):
            self.assertIn(f'[editable path="CampusLuminaire{i:02d}"]',result)
            self.assertIn(f'1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, {y}, {z})',result)

    def test_reject_changed_runtime_layout(self):
        with self.assertRaises(ValueError):
            fixture_datums("const CENTERS = []\nconst ROTATED = []")
