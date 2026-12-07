import sys
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"lighting/automation"))
from prepare_campus import EXPERIMENTS
from prepare_campus_finish import boxes, openings, render_scene

class CampusFinish(unittest.TestCase):
    def test_frame_clear_aperture(self):
        rows=boxes()
        for i,(axis,x,z,width,height,wall) in enumerate(openings()):
            along=0 if axis=="x" else 2
            center=x if axis=="x" else z
            frames=[r for r in rows if r["name"].startswith(f"Portal{i}Face")]
            self.assertEqual(len(frames),6)
            for row in frames:
                if "Jamb" in row["name"]:
                    self.assertGreaterEqual(abs(row["center"][along]-center)-row["size"][along]/2+1e-6,width/2)
                else:
                    self.assertGreaterEqual(row["center"][1]-row["size"][1]/2+1e-6,height)
    def test_scene_inventory(self):
        rows=boxes()
        self.assertEqual(len(list(openings())),7)
        self.assertEqual(len(rows),len({r["name"] for r in rows}))
        self.assertTrue(all(min(r["size"])>0 for r in rows))
        text=render_scene(rows)
        self.assertEqual(text.count('type="MeshInstance3D"'),len(rows))
        self.assertEqual(text.count("add_uv2 = true"),len(rows))
        self.assertNotIn("CollisionShape3D",text)
    def test_lighting_trial_only_adds_two_emitters(self):
        self.assertEqual(EXPERIMENTS["architectural-fitout"],EXPERIMENTS["breakroom-fitout"])
        self.assertEqual(EXPERIMENTS["architectural-lit"][:-2],EXPERIMENTS["architectural-fitout"])
        self.assertEqual(len(EXPERIMENTS["architectural-lit"]),6)
