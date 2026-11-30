"""Geometry contract checks require neither Blender nor Godot."""
import unittest
from synaxis_frontage_layout import front_wall_boxes, window_boxes, DOOR_HALF_WIDTH, WALL_HEIGHT

def bounds(box):
    c,s = box
    return tuple((p-d/2,p+d/2) for p,d in zip(c,s))

class FrontageLayout(unittest.TestCase):
    def test_production_dimensions(self):
        self.assertEqual(front_wall_boxes(),[
            ((-4.9,1.75,-10.0),(7.2,3.5,.25)),
            ((4.9,1.75,-10.0),(7.2,3.5,.25))])
    def test_real_openings(self):
        opaque=front_wall_boxes(True)
        panes=window_boxes()
        self.assertEqual(len(opaque),8)
        self.assertEqual(len(panes),2)
        for pane in panes:
            px,py,pz=bounds(pane)
            self.assertGreaterEqual(py[0],.89)
            self.assertLessEqual(py[1],2.71)
            for wall in opaque:
                wx,wy,wz=bounds(wall)
                overlap_x=min(px[1],wx[1])-max(px[0],wx[0])
                overlap_y=min(py[1],wy[1])-max(py[0],wy[0])
                self.assertFalse(overlap_x>1e-8 and overlap_y>1e-8)
        baseline=sum(s[0]*s[1] for _,s in front_wall_boxes())
        reduced=sum(s[0]*s[1] for _,s in opaque)
        glazing=sum(s[0]*s[1] for _,s in panes)
        self.assertAlmostEqual(baseline,reduced+glazing)
        for box in opaque+panes:
            x,y,z=bounds(box)
            self.assertTrue(x[1]<=-DOOR_HALF_WIDTH+1e-8 or x[0]>=DOOR_HALF_WIDTH-1e-8)
            self.assertGreaterEqual(y[0],-1e-8)
            self.assertLessEqual(y[1],WALL_HEIGHT+1e-8)

if __name__=="__main__":
    unittest.main()
