"""Atlas mutation tests run offline, without a renderer."""
import unittest

from check_city_survey import ATLAS, check, load


class Atlas(unittest.TestCase):
    def test_canonical(self):
        check(load(ATLAS))

    def test_conflicts(self):
        for change, reason in (
            (lambda d: d.update(revision=1), "revision"),
            (lambda d: d["sources"].clear(), "drift"),
            (lambda d: d["parcels"].append(d["parcels"][0]), "duplicate"),
            (lambda d: d["blocks"][0]["edges"].reverse(), "Street"),
            (lambda d: d["stations"][0][3].clear(), "M-Line"),
            (lambda d: d["parcels"][0].update(owner="res://scripts/../project.godot"), "source"),
            (lambda d: d["parcels"][0].update(hinge=[0,0,0]), "hinge"),
            (lambda d: d["parcels"][0].update(size=[36,10,9]), "footprint"),
            (lambda d: d["parcels"][0].update(boxes=[]), "collision"),
            (lambda d: d["parcels"][0].update(family="Unknown"), "family"),
            (lambda d: d["parcels"][0]["access"].__setitem__(2, .4), "doorway"),
        ):
            data = load(ATLAS)
            change(data)
            with self.subTest(reason=reason), self.assertRaisesRegex(ValueError, reason):
                check(data)
