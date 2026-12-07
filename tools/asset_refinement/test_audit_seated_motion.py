import struct
import unittest
from audit_seated_motion import motion_rows, rig_signature


class SeatedMotionTests(unittest.TestCase):
    def test_real_keys_not_just_clip_name(self):
        nodes = [{"name": n} for n in ("LeftArm", "LeftForeArm", "RightArm", "RightForeArm")]
        binary = struct.pack("<2f8f8f", 0, 1, 0,0,0,1, 0,0,.2,.98, 0,0,0,1, 0,0,0,-1)
        doc = {"nodes":nodes,"skins":[{"joints":[0,1,2,3]}],
               "bufferViews":[{"byteOffset":0,"byteLength":8},{"byteOffset":8,"byteLength":32},{"byteOffset":40,"byteLength":32}],
               "accessors":[{"bufferView":0,"componentType":5126,"count":2,"type":"SCALAR"},
                            {"bufferView":1,"componentType":5126,"count":2,"type":"VEC4"},
                            {"bufferView":2,"componentType":5126,"count":2,"type":"VEC4"}],
               "animations":[{"name":"Seated typing","samplers":[{"input":0,"output":1},{"input":0,"output":2}],
                              "channels":[{"sampler":0,"target":{"node":i,"path":"rotation"}} for i in range(4)]}]}
        row = motion_rows(doc,binary)[0]
        self.assertTrue(row["bilateral_arm_motion"])
        self.assertEqual(row["activity_name_hints"],["TYPE"])
        self.assertFalse(row["contact_proven"])
        doc["animations"][0]["channels"][3]["sampler"]=1
        row=motion_rows(doc,binary)[0]
        self.assertFalse(row["bilateral_arm_motion"])
        self.assertNotIn("RightForeArm",row["moving_joints"])
        doc["accessors"][0]["count"]=100
        with self.assertRaisesRegex(ValueError,"bounds"):
            motion_rows(doc,binary)

    def test_rest_change_requires_review(self):
        doc={"nodes":[{"name":"Hips","children":[1]},{"name":"Spine"}],"skins":[{"joints":[0,1]}]}
        before=rig_signature(doc)
        doc["nodes"][1]["translation"]=[0,.1,0]
        self.assertNotEqual(before,rig_signature(doc))
