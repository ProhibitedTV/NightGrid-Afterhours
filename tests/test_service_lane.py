"""Read the shipped geometry, independently of Blender and Godot imports."""
from hashlib import sha256
import json
from math import isfinite
from pathlib import Path
import struct
import unittest

ROOT = Path(__file__).resolve().parents[1]
KIT = ROOT / "assets/models/nightgrid/high_street"


class LaneModels(unittest.TestCase):
    def test_traceable(self):
        for stem, manifest in (("street", "source"), ("service_lane", "service_lane")):
            receipt = json.loads((KIT / (manifest+".json")).read_bytes())
            self.assertEqual(receipt["glb_sha256"], sha256((KIT / (stem+".glb")).read_bytes()).hexdigest())
            if "source_sha256" in receipt:
                content = (ROOT / receipt["source"]).read_text(encoding="utf8")
                self.assertEqual(receipt["source_sha256"], sha256(content.encode()).hexdigest())

    def test_ready_for_import(self):
        data = (KIT / "service_lane.glb").read_bytes()
        magic, version, size, length, tag = struct.unpack_from("<4sIII4s", data)
        self.assertEqual((magic, version, size, tag), (b"glTF", 2, len(data), b"JSON"))
        doc = json.loads(data[20:20+length])
        self.assertNotIn("images", doc)
        self.assertEqual(len(doc["buffers"]), 1)
        self.assertNotIn("uri", doc["buffers"][0])
        payload = memoryview(data)[28+length:]
        self.assertEqual(len(payload), doc["buffers"][0]["byteLength"])

        def read(index):
            item = doc["accessors"][index]
            view = doc["bufferViews"][item["bufferView"]]
            fmt = {"SCALAR":"<I", "VEC2":"<2f", "VEC3":"<3f"}[item["type"]]
            start = view["byteOffset"]
            block = list(struct.iter_unpack(fmt, payload[start:start+view["byteLength"]]))
            self.assertEqual(len(block), item["count"])
            return block

        names = {"Exchange", "Research", "MachineHall", "AirPlant", "Duplex", "Residence"}
        self.assertEqual({node["name"] for node in doc["nodes"]}, names)
        counts = {}
        for mesh in doc["meshes"]:
            name = mesh["name"]
            counts[name] = 0
            points = []
            for part in mesh["primitives"]:
                attributes = part["attributes"]
                positions = read(attributes["POSITION"])
                points.extend(positions)
                normals = read(attributes["NORMAL"])
                uv = read(attributes["TEXCOORD_0"])
                self.assertEqual(len(positions), len(normals))
                self.assertEqual(len(uv), len(normals))
                self.assertTrue(all(isfinite(c) for row in positions+normals+uv for c in row))
                self.assertTrue(all(.999 < sum(c*c for c in n) < 1.001 for n in normals))
                indices = [i for i, in read(part["indices"])]
                self.assertEqual(len(indices) % 3, 0)
                counts[name] += len(indices)//3
                for a, b, c in zip(indices[::3], indices[1::3], indices[2::3]):
                    u, v = uv[a]
                    area = (uv[b][0]-u)*(uv[c][1]-v)-(uv[b][1]-v)*(uv[c][0]-u)
                    self.assertGreater(abs(area), 1e-10, name+" collapsed UV")
            x, y, z = zip(*points)
            # 14.28 m pitches. Leave the front walkway and the lane open.
            self.assertLess(max(map(abs, x)), 7.14, name)
            self.assertGreater(min(z), -5.0, name)
            self.assertLess(max(z), 5.0, name)
            self.assertLess(min(y), -.3, name)
            self.assertGreater(max(y), 7.5, name)
            self.assertLess(max(y), 25., name)
        self.assertEqual(counts, json.loads((KIT / "service_lane.json").read_bytes())["triangles"])


if __name__ == "__main__":
    unittest.main()
