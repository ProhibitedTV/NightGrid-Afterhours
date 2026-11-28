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
