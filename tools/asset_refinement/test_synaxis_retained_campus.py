import unittest
from synaxis_retained_campus import (PODIUM, BREAKROOM, PORTAL, PORTAL_HEIGHT,
    east_wall_boxes, annex_boxes, ORIGIN_XZ, CURB_X_MAX, CURB_Z_MAX,
    CLEAR_PATH_MIN, WALL_THICKNESS, ROUTE, EGRESS_ROUTE, REAR_EXIT_HEIGHT,
    PARTY_OFFSET)

class RetainedCampus(unittest.TestCase):
    def test_original_area_and_parking(self):
        x0,z0,x1,z1=PODIUM
        self.assertEqual(340+(x1-x0)*(z1-z0),970)
        self.assertEqual((BREAKROOM[2]-BREAKROOM[0])*(BREAKROOM[3]-BREAKROOM[1]),63.25)
        self.assertGreater(x0,7.7)  # retained parking half width
        self.assertGreaterEqual(CURB_X_MAX-(ORIGIN_XZ[0]+x1+WALL_THICKNESS/2),CLEAR_PATH_MIN)
        self.assertGreaterEqual(CURB_Z_MAX-(ORIGIN_XZ[1]+z1+WALL_THICKNESS/2),CLEAR_PATH_MIN)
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
        self.assertEqual(len(boxes),25)
        for name,center,size,material in boxes:
            self.assertTrue(all(s>0 for s in size))
            self.assertIn(material,("Stone","White"))

    def test_route_clearance(self):
        # Sweep a conservative 0.32 m radius through the axis-aligned
        # floor-level collision envelopes, including the actual tower portal.
        walls=[(c,s) for _,c,s,_ in annex_boxes()]+east_wall_boxes(True)
        radius=.32
        for route in (ROUTE,EGRESS_ROUTE):
            for a,b in zip(route,route[1:]):
                self.assertTrue(a[0]==b[0] or a[1]==b[1])
                for c,s in walls:
                    if c[1]-s[1]/2>1.8 or c[1]+s[1]/2<=0:
                        continue
                    x0,x1=sorted((a[0],b[0]))
                    z0,z1=sorted((a[1],b[1]))
                    self.assertFalse(x0-radius<c[0]+s[0]/2 and x1+radius>c[0]-s[0]/2
                                     and z0-radius<c[2]+s[2]/2 and z1+radius>c[2]-s[2]/2,
                                     (a,b,c,s))
        self.assertGreaterEqual(REAR_EXIT_HEIGHT,2.4)
        # Retain party tabletop inside the reduced breakroom.
        x,z=-4.2+PARTY_OFFSET[0],8.12+PARTY_OFFSET[2]
        self.assertGreater(x-1.7,BREAKROOM[0])
        self.assertLess(x+1.7,BREAKROOM[2])
        self.assertGreater(z-.51,BREAKROOM[1])
        self.assertLess(z+.51,BREAKROOM[3])

if __name__=="__main__":
    unittest.main()
