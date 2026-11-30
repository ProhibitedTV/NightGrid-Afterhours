import unittest
from synaxis_retained_campus import PODIUM, BREAKROOM, PORTAL, PORTAL_HEIGHT, east_wall_boxes, annex_boxes

class RetainedCampus(unittest.TestCase):
    def test_original_area_and_parking(self):
        x0,z0,x1,z1=PODIUM
        self.assertEqual(340+(x1-x0)*(z1-z0),970)
        self.assertEqual((BREAKROOM[2]-BREAKROOM[0])*(BREAKROOM[3]-BREAKROOM[1]),87.5)
        self.assertGreater(x0,7.7)  # retained parking half width
        self.assertLess(76.5+x1,107.56)
        self.assertLess(-33.88+z1,-8.44)
    def test_portal_geometry(self):
        self.assertEqual(east_wall_boxes(),[((8.5,1.75,0),(.25,3.5,20))])
        boxes=east_wall_boxes(True)
        self.assertAlmostEqual(sum(s[1]*s[2] for _,s in boxes),70-(PORTAL[1]-PORTAL[0])*PORTAL_HEIGHT)
        for center,size in boxes:
            lo,hi=center[2]-size[2]/2,center[2]+size[2]/2
            if hi>PORTAL[0]+1e-8 and lo<PORTAL[1]-1e-8:
                self.assertAlmostEqual(center[1]-size[1]/2,PORTAL_HEIGHT)
    def test_annex_assembly(self):
        boxes=annex_boxes()
        self.assertEqual(len(boxes),23)
        for name,center,size,material in boxes:
            self.assertTrue(all(s>0 for s in size))
            self.assertIn(material,("Stone","White"))

if __name__=="__main__":
    unittest.main()
