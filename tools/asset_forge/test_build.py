"""Recipe contract tests require only the standard library."""
import unittest
from unittest.mock import patch

from build import RECIPE, read, validate, build


class RecipeTests(unittest.TestCase):
    def test_registered(self):
        spec = read(RECIPE)
        validate(spec)
        validate(dict(spec, blender="4.5.0"))

    def test_reject_malformed_before_launch(self):
        spec = read(RECIPE)
        with patch("build.subprocess.check_output") as start:
            for key, value in (("dimensions_m", [0, .2, .1]), ("schema", True),
                               ("dimensions_m", [1., float("inf"), 1.]),
                               ("blender", "latest"), ("segments", 3),
                               ("bore_m", .3), ("lip_m", .025), ("seed", -4),
                               ("script", "untrusted.py"), ("id", "../name")):
                with self.subTest(key=key), self.assertRaises(ValueError):
                    build("blender", dict(spec, **{key: value}), None)
            start.assert_not_called()
