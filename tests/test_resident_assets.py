"""Offline public character and source inventory. No Blender, network or private bank."""
import hashlib
import json
from pathlib import Path
import struct
import unittest

BASE = Path(__file__).resolve().parents[1] / "assets/models/nightgrid"
ROOT = BASE / "residents"
MANIFEST = json.loads((ROOT / "manifest.json").read_text())


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_glb(path):
    data = path.read_bytes()
    magic, version, total, size, kind = struct.unpack_from("<4sIII4s", data)
    if (magic, version, total, kind) != (b"glTF", 2, len(data), b"JSON"):
        raise ValueError(path)
    return json.loads(data[20:20+size]), data[28+size:]


class Residents(unittest.TestCase):
    def test_public_assets(self):
        self.assertEqual(set(MANIFEST), {"rigger", "technician", "agent", "dispatcher", "clerk", "surveyor"})
        self.assertEqual(set(MANIFEST), {p.stem for p in ROOT.glob("*.glb")})
        for role, record in MANIFEST.items():
            with self.subTest(role=role):
                name = record["source"]
                directory = "courier" if name == "morrow_courier" else "synaxis_staff"
                source = BASE / directory / (name + ".glb")
                output = ROOT / (role + ".glb")
                self.assertEqual(sha(source), record["source_sha256"])
                self.assertEqual(sha(output), record["sha256"])
                self.assertGreater(record["morph_vertices"], 150)
                scene, blob = read_glb(output)
                self.assertEqual(len(scene["meshes"]), 1)
                joints = scene["skins"][0]["joints"]
                self.assertEqual(len(joints), 66)
                self.assertEqual({a["name"].lower() for a in scene["animations"]}, {"idle", "walk", "wave", "look_around"})
                for clip in scene["animations"]:
                    self.assertTrue(set(joints) <= {c["target"]["node"] for c in clip["channels"]})
                names = {m["name"] for m in scene["materials"]}
                self.assertTrue({"Skin", "Hair", "Eyes", "Eyebrows", "Eyelashes"} <= names)
                self.assertTrue(names & {"Techwear jacket", "Suit jacket"})
                self.assertFalse(any(n.startswith(("Backpack", "Morrow Dispatch")) for n in names))
                self.assertTrue(any("normalTexture" in m for m in scene["materials"]))
                for image in scene["images"]:
                    view = scene["bufferViews"][image["bufferView"]]
                    offset = view.get("byteOffset", 0)
                    self.assertEqual(blob[offset:offset+8], b"\x89PNG\r\n\x1a\n")
                    self.assertLessEqual(max(struct.unpack_from(">II", blob, offset+16)), 512)
                triangles = 0
                for primitive in scene["meshes"][0]["primitives"]:
                    attributes = primitive["attributes"]
                    triangles += scene["accessors"][primitive["indices"]]["count"] // 3
                    self.assertTrue({"NORMAL", "TEXCOORD_0", "POSITION"} <= attributes.keys())
                    for attr, fmt, component in [("JOINTS_0", "<4B", 5121), ("WEIGHTS_0", "<4f", 5126)]:
                        accessor = scene["accessors"][attributes[attr]]
                        self.assertEqual(accessor["componentType"], component)
                        view = scene["bufferViews"][accessor["bufferView"]]
                        offset = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
                        self.assertEqual(accessor["count"], scene["accessors"][attributes["POSITION"]]["count"])
                        values = struct.iter_unpack(fmt, blob[offset:offset+accessor["count"]*struct.calcsize(fmt)])
                        if attr == "JOINTS_0":
                            self.assertTrue(all(max(v) < len(joints) for v in values))
                        else:
                            self.assertTrue(all(min(v) >= 0 and abs(sum(v)-1) < .0001 for v in values))
                self.assertEqual(triangles, record["triangles"])
                self.assertLess(triangles, 23000)
                print(role, triangles, "triangles", len(scene["images"]), "maps")


if __name__ == "__main__":
    unittest.main()
