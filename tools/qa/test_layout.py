import unittest

from check_layout import ATLAS, INDEX, PLAN, read, validate


class Registry(unittest.TestCase):
    def setUp(self):
        self.doc = read(ATLAS)
        self.source = PLAN.read_text(encoding="utf-8")
        self.index = read(INDEX)

    def verify(self):
        validate(self.doc, self.source, self.index)

    def test_registry(self):
        self.verify()

    def test_repeated_address(self):
        self.source = self.source.replace("const PARCEL_CODES = {", 'const PARCEL_CODES = {"0,0": [],')
        self.assertRaisesRegex(ValueError, "Duplicate registry", self.verify)

    def test_unknown_profile(self):
        self.source = self.source.replace('["N3", "N4"]', '["missing", "N4"]', 1)
        self.assertRaisesRegex(ValueError, "profile", self.verify)

    def test_version(self):
        self.source = self.source.replace("WORLD_LAYOUT_VERSION = 2", "WORLD_LAYOUT_VERSION = 3")
        self.assertRaisesRegex(ValueError, "version", self.verify)

    def test_randomness(self):
        self.source += "\nvar choice = randi()\n"
        self.assertRaisesRegex(ValueError, "randomization", self.verify)

    def test_displacement(self):
        self.doc["parcels"][0]["boxes"][0][0][2] += .1
        self.assertRaisesRegex(ValueError, "digest|entry", self.verify)

    def test_sidewalk(self):
        self.doc["walk_candidates"][2][1][2] += .3
        self.doc["walk_candidates"][2][2][2] += .3
        self.assertRaisesRegex(ValueError, "connector", self.verify)

    def test_bounds(self):
        self.doc["parcels"][0]["front"][0] = 3000
        self.assertRaisesRegex(ValueError, "footprint", self.verify)

    def test_traversal(self):
        self.doc["parcels"][0]["owner"] = "res://scripts/../scripts/world_plan.gd"
        self.assertRaisesRegex(ValueError, "invalid source", self.verify)

    def test_license(self):
        next(iter(self.index["assets"].values()))["license"] = ""
        self.assertRaisesRegex(ValueError, "license", self.verify)
