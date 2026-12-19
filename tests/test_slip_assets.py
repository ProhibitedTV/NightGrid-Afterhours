"""Asset parity checks for the imported harbour kit, with no Blender dependency."""
import hashlib
import json
import struct
import unittest
from pathlib import Path

BASE = Path(__file__).resolve().parents[1] / "assets/models/nightgrid/north_slip"


class SlipAssets(unittest.TestCase):
    def test_source_and_footprints(self):
        manifest = json.loads((BASE / "tidal.json").read_text())
        for filename, digest in manifest["sha256"].items():
            self.assertEqual(hashlib.sha256((BASE / filename).read_bytes()).hexdigest(), digest)
        glb = (BASE / "tidal.glb").read_bytes()
        self.assertEqual(struct.unpack_from("<4sII", glb), (b"glTF", 2, len(glb)))
        size = struct.unpack_from("<I", glb, 12)[0]
        model = json.loads(glb[20:20 + size])
        nodes = {node["name"]: model["meshes"][node["mesh"]] for node in model["nodes"]}
        self.assertEqual(set(nodes), {"Twins", "Outboard", "Ladder", "Lantern", "Bitts",
                                      "BittsFar", "Lining", "Pontoon", "Piles"})
        counts = {}
        for key, mesh in nodes.items():
            counts[key] = 0
            for primitive in mesh["primitives"]:
                self.assertTrue({"POSITION", "NORMAL", "TANGENT", "TEXCOORD_0"}
                                .issubset(primitive["attributes"]), key)
                indices = model["accessors"][primitive["indices"]]["count"]
                self.assertEqual(indices % 3, 0)
                counts[key] += indices // 3
        self.assertEqual(counts, manifest["triangles"])
        self.assertLess(counts["BittsFar"], counts["Bitts"] / 2)
        self.assertLess(sum(counts.values()), 42000)
        self.assertIn("Opal glass", {m["name"] for m in model["materials"]})
        self.assertIn("meshes/generate_lods=true", (BASE / "tidal.glb.import").read_text())

    def test_slope_bake(self):
        texture = (BASE / "wind_sea.png").read_bytes()
        self.assertEqual(struct.unpack_from(">IIBB", texture, 16), (512, 512, 8, 2))
        self.assertIn("mipmaps/generate=true", (BASE / "wind_sea.png.import").read_text())


if __name__ == "__main__":
    unittest.main()
