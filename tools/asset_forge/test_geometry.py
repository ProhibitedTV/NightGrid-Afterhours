"""Make real binary glTF fixtures with one controlled defect per test."""
import copy
import json
import struct
import tempfile
import unittest
from pathlib import Path

from catalog import HERE, read
from geometry import profile, report
from review import transitions


def triangle():
    data = bytearray()
    doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}],
           "nodes": [{"name": "Bracket", "mesh": 0, "children": [1]}, {"name": "Socket"}],
           "meshes": [{"primitives": [{"indices": 4, "material": 0, "attributes": {
               "POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2, "TANGENT": 3}}]}],
           "bufferViews": [], "accessors": [], "materials": [{}]}
    for kind, values in (("VEC3", [0,0,0, 1,0,0, 0,1,0]), ("VEC3", [0,0,1]*3),
                         ("VEC2", [0,0, 1,0, 0,1]), ("VEC4", [1,0,0,1]*3),
                         ("SCALAR", [0,1,2])):
        indices = kind == "SCALAR"
        block = struct.pack("<" + ("H" if indices else "f") * len(values), *values)
        doc["accessors"].append({"bufferView": len(doc["bufferViews"]), "type": kind,
                                 "componentType": 5123 if indices else 5126, "count": 3})
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(data), "byteLength": len(block)})
        data += block
    doc["buffers"] = [{"byteLength": len(data)}]
    doc["accessors"][0].update(min=[0,0,0], max=[1,1,0])
    return doc, data


def pack(doc, data):
    text = json.dumps(doc).encode()
    text += b" " * (-len(text) % 4)
    data = data + b"\0" * (-len(data) % 4)
    return (struct.pack("<4sIII4s", b"glTF", 2, 28+len(text)+len(data), len(text), b"JSON")
            + text + struct.pack("<I4s", len(data), b"BIN\0") + data)


class Geometry(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.path = Path(directory.name) / "tiny.glb"
        self.budget = dict(near_triangles=1, surfaces=1, materials=1, texture_px=64)

    def check(self, data):
        self.path.write_bytes(data)
        return profile(self.path, self.budget, sockets=["Socket"])

    def test_file_formats(self):
        doc, data = triangle()
        self.assertEqual(self.check(pack(doc, data))["triangles"], 1)
        self.path = self.path.with_suffix(".gltf")
        doc["buffers"][0]["uri"] = "tiny.bin"
        self.path.with_suffix(".bin").write_bytes(data)
        self.assertEqual(self.check(json.dumps(doc).encode())["surfaces"], 1)
        with self.assertRaisesRegex(ValueError, "Unregistered"):
            profile(self.path, self.budget, registered=set())

    def test_binary(self):
        doc, data = triangle()
        with self.assertRaisesRegex(ValueError, "chunk"):
            self.check(pack(doc, data)[:-1])
        for values in ((0,2,1), (0,1,3), (0,0,1)):
            with self.subTest(values=values), self.assertRaises(ValueError):
                self.check(pack(doc, data[:-6] + struct.pack("<3H", *values)))
        for val in (float("nan"), float("inf"), -999):
            with self.assertRaisesRegex(ValueError, "metric vertex"):
                self.check(pack(doc, struct.pack("<f", val) + data[4:]))

    def test_metadata(self):
        for modify in (
            lambda d: d.update(extensionsRequired=["unknown"]),
            lambda d: d.update(animations=[{}]),
            lambda d: d.update(skins=[{"joints": [42]}]),
            lambda d: d.update(images=[{"uri": "https://invalid.example/s.png"}]),
            lambda d: d.update(images=[{"uri": "../other.png"}]),
            lambda d: d["nodes"][0].update(name="Box-colonly"),
            lambda d: d["nodes"][0].update(children=[1,1]),
            lambda d: d["nodes"][0].update(scale=[-1,1,1]),
            lambda d: d["nodes"][1].update(name="Unknown"),
            lambda d: d["accessors"][0].update(max=[99,1,0]),
            lambda d: d["bufferViews"][0].update(byteOffset=-1),
            lambda d: d["accessors"][1].update(bufferView=7),
            lambda d: d["accessors"][2].update(count=4),
            lambda d: d["accessors"][3].update(type="VEC3"),
            lambda d: d["materials"].append({}),
        ):
            doc, data = triangle()
            modify(doc)
            with self.subTest(modify=modify), self.assertRaises(ValueError):
                self.check(pack(doc, data))

    def test_live_and_empty(self):
        self.assertEqual(report({"schema": 1, "assets": []}), [])
        doc = read(HERE / "catalog.json")
        rows = report(doc)
        if rows:
            self.assertEqual(rows[0]["geometry"]["triangles"], 22562)

    def test_review(self):
        doc = {"assets": [{"id": "proof", "build": 1, "status": "candidate", "files": []}]}
        transitions({"assets": []}, doc)
        changed = copy.deepcopy(doc)
        changed["assets"][0]["status"] = "integrated"
        with self.assertRaisesRegex(ValueError, "stage"):
            transitions(doc, changed)
        changed["assets"][0].update(status="generated", files=[{"path": "different"}])
        with self.assertRaisesRegex(ValueError, "build"):
            transitions(doc, changed)
        changed["assets"][0]["build"] = 2
        transitions(doc, changed)
