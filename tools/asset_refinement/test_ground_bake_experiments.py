import sys
from pathlib import Path
import unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"lighting/automation"))
from prepare_pilot import experimental_source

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
        self.assertEqual(result.count('parent="ReturnTrialLuminaire"'),5)
        self.assertIn('1, 6.5, 3.294, 8.65)',result)
        self.assertEqual(result.count('emission_energy_multiplier = 9.0'),1)
        self.assertNotIn('bounces = 6',result)
        self.assertNotIn('generate_probes_subdiv = 3',result)
        with self.assertRaises(ValueError):
            experimental_source(result,"synaxis-ground","return-fixture")
        with self.assertRaises(ValueError):
            experimental_source(src,"reception","return-fixture")
