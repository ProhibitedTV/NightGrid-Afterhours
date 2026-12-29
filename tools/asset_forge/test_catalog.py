import copy
import unittest

from catalog import HERE, local, read, validate


class CatalogTests(unittest.TestCase):
    def setUp(self):
        self.doc = read(HERE / "catalog.json")
        if not self.doc["assets"]:
            self.skipTest("No registered models")
        self.asset = self.doc["assets"][0]

    def test_valid(self):
        self.assertEqual(validate(self.doc)[0]["id"], "brickwater.service-spine")
        self.assertEqual(validate({"schema": 1, "assets": []}), [])

    def test_paths(self):
        for path in ("tools/../project.godot", "tools//thing", "C:/Windows/system.ini",
                     "tools/./script.py", "tools/link:stream", "assets/models/NUL.glb",
                     "https://example.org/test", "tools\\..\\secret", "/etc/passwd"):
            with self.subTest(path=path), self.assertRaisesRegex(ValueError, "Unsafe path"):
                local(path)

    def test_invalid_records(self):
        cases = [
            ("files.0.sha256", "0"*64, "Hash"),
            ("files.0.bytes", -1, "Hash"),
            ("files.0.path", "tools/../README.md", "Unsafe"),
            ("sources.0.license", "maybe free", "license"),
            ("sources.1.origin", "https://example.com/", "source mismatch"),
            ("sources.0.origin", "file:///local", "origin"),
            ("build", True, "build"),
            ("build", 0, "build"),
            ("geometry.pivot", [0, 1, float("nan")], "pivot"),
            ("geometry.units", "cm", "metric"),
            ("budget.texture_px", "1K", "budget"),
            ("budget.far_triangles", 90000, "budget"),
            ("depends", ["missing"], "dependency"),
            ("depends", [self.asset["id"]], "cyclic"),
            ("owner", "scripts/world.gd", "binding"),
            ("status", "native-approved", "creator"),
            ("approval", "CI passed", "creator"),
        ]
        for route, value, reason in cases:
            with self.subTest(route=route), self.assertRaisesRegex(ValueError, reason):
                entry = copy.deepcopy(self.asset)
                fields = route.split(".")
                target = entry
                for key in fields[:-1]:
                    target = target[int(key) if key.isdigit() else key]
                target[fields[-1]] = value
                validate({"schema": 1, "assets": [entry]})

    def test_duplicate(self):
        self.doc["assets"].append(copy.deepcopy(self.asset))
        with self.assertRaisesRegex(ValueError, "Duplicate asset"):
            validate(self.doc)
        self.doc["assets"][-1]["id"] = "other"
        with self.assertRaisesRegex(ValueError, "already registered"):
            validate(self.doc)
