import tempfile
from pathlib import Path
import types
import unittest
from unittest.mock import Mock

import sfx_batch as batch


class SetupOnly(unittest.TestCase):
    def test_setup_no_generation(self):
        with tempfile.TemporaryDirectory() as tmp:
            loader=Mock()
            batch.setup_backend(loader,"small-sfx","cpu",Path(tmp),
                lambda _:types.SimpleNamespace(free=50*1024**3))
            loader.assert_called_once_with("small-sfx",device="cpu",model_half=False)
            loader.return_value.generate.assert_not_called()

    def test_space_guard(self):
        with tempfile.TemporaryDirectory() as tmp:
            loader=Mock()
            with self.assertRaises(ValueError):
                batch.setup_backend(loader,"small-sfx","cpu",Path(tmp),
                    lambda _:types.SimpleNamespace(free=30*1024**3))
            loader.assert_not_called()

    def test_post_load_reserve(self):
        with tempfile.TemporaryDirectory() as tmp:
            loader=Mock()
            free=iter((50,24))
            with self.assertRaises(ValueError):
                batch.setup_backend(loader,"small-sfx","cuda",Path(tmp),
                    lambda _:types.SimpleNamespace(free=next(free)*1024**3))
            loader.assert_called_once_with("small-sfx",device="cuda",model_half=True)
