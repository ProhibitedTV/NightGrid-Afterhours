import sys
from pathlib import Path
import unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"lighting/automation"))
from prepare_pilot import experimental_source, validate_glazed_candidate
import tempfile
import hashlib
import json
sys.path.insert(0,str(Path(__file__).resolve().parent))
from synaxis_frontage_layout import front_wall_boxes, window_boxes, preview_scene

class GroundExperiments(unittest.TestCase):
    def test_one_factor_and_unchanged_witnesses(self):
        src='[node name="Indirect" type="LightmapGI"]\ndirectional = true\n\n[node name="ReceptionReturn" type="LightmapProbe" parent="Indirect"]\n'
        self.assertEqual(experimental_source(src,"synaxis-ground","baseline"),src)
        for experiment,line in (("probe16","generate_probes_subdiv = 3\n"),("bounce6","bounces = 6\n")):
            result=experimental_source(src,"synaxis-ground",experiment)
            self.assertEqual(result.replace(line,""),src)
            with self.assertRaises(ValueError):
                experimental_source(result,"synaxis-ground",experiment)
        with self.assertRaises(ValueError):
            experimental_source(src,"reception","probe16")


    def test_local_fixture(self):
        scene=Path(__file__).resolve().parents[2]/"scenes/synaxis/ground_envelope.tscn"
        src=scene.read_text()
        result=experimental_source(src,"synaxis-ground","return-fixture")
        self.assertEqual(result.count('[node name="ReceptionReturn"'),1)
        self.assertEqual(result.count('[node name="ReceptionStaff"'),1)
        self.assertEqual(result.count('[node name="ReceptionApproach"'),1)
        self.assertEqual(result.count('parent="ReturnLuminaire"'),5)
        self.assertIn('1, 6.55, 3.294, 8.55)',result)
        self.assertEqual(result.count('emission_energy_multiplier = 9.0'),1)
        self.assertNotIn('bounces = 6',result)
        self.assertNotIn('generate_probes_subdiv = 3',result)
        with self.assertRaises(ValueError):
            experimental_source(result,"synaxis-ground","return-fixture")
        with self.assertRaises(ValueError):
            experimental_source(src,"reception","return-fixture")

    def test_glazing_candidate_hash_and_datum(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory=Path(temporary)
            model=directory/"ground_envelope_glazed_candidate.glb"
            model.write_bytes(b"test shell")
            data={"mode":"candidate-not-production","requires_rebake":True,
                  "opaque_front_wall_boxes":front_wall_boxes(True),"transparent_pane_boxes":window_boxes(),
                  "shell_sha256":hashlib.sha256(model.read_bytes()).hexdigest()}
            manifest=directory/"frontage_layout.json"
            manifest.write_text(json.dumps(data))
            self.assertEqual(validate_glazed_candidate(directory)[1],data["shell_sha256"])
            model.write_bytes(b"wrong shell")
            with self.assertRaises(ValueError):
                validate_glazed_candidate(directory)
            model.write_bytes(b"test shell")
            data["transparent_pane_boxes"]=[]
            manifest.write_text(json.dumps(data))
            with self.assertRaises(ValueError):
                validate_glazed_candidate(directory)

    def test_glazed_preview_is_separate_and_collision_backed(self):
        scene=preview_scene()
        self.assertIn('path="res://scenes/synaxis/ground_envelope.tscn"',scene)
        self.assertEqual(scene.count('type="StaticBody3D"'),10)
        self.assertEqual(scene.count('type="CollisionShape3D"'),10)
        self.assertEqual(scene.count('shape = SubResource("PaneCollision")'),2)
        self.assertEqual(scene.count('mesh = SubResource("PaneMesh")'),2)
        self.assertEqual(scene.count('mesh = SubResource("FrameMesh")'),10)
        self.assertIn('transparency = 1',scene)
        self.assertNotIn("LightmapGIData",scene)
