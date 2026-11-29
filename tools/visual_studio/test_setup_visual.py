"""Setup contract tests; no model load, network or privileged mounts."""
import os
from pathlib import Path
import subprocess
import sys
import types
import unittest
from unittest.mock import patch
import worker


class VisualSetup(unittest.TestCase):
    def test_explicit_permission(self):
        with patch.dict(os.environ, {"ANUBIS_SETUP_APPROVED": "0"}):
            with self.assertRaises(ValueError):
                worker.prepare_backend("image")
        with patch.dict(os.environ, {"ANUBIS_SETUP_APPROVED": "1"}):
            with self.assertRaises(ValueError):
                worker.prepare_backend("unexpected")

    def test_prepare_does_not_generate(self):
        torch=types.SimpleNamespace(cuda=types.SimpleNamespace(is_available=lambda:True))
        with patch.dict(sys.modules, {"torch":torch}), patch.dict(os.environ, {"ANUBIS_SETUP_APPROVED":"1"}):
            with patch.object(worker,"image_backend") as image, patch.object(worker,"mesh_backend") as mesh:
                worker.prepare_backend("image")
                image.assert_called_once_with()
                image.return_value.assert_not_called()
                mesh.assert_not_called()
                worker.prepare_backend("mesh")
                mesh.assert_called_once_with()
                mesh.return_value.assert_not_called()

    def test_cuda_required(self):
        torch=types.SimpleNamespace(cuda=types.SimpleNamespace(is_available=lambda:False))
        with patch.dict(sys.modules, {"torch":torch}), patch.dict(os.environ, {"ANUBIS_SETUP_APPROVED":"1"}):
            with patch.object(worker,"image_backend") as image:
                with self.assertRaises(RuntimeError):
                    worker.prepare_backend("image")
                image.assert_not_called()

    def test_launcher_rejects_without_terms(self):
        script=Path(__file__).with_name("run_anubis_visual.sh")
        for args in (["setup"],["setup","--anything"],["setup","--accept-model-terms","extra"]):
            r=subprocess.run(["bash",str(script),*args],capture_output=True,text=True,timeout=10)
            self.assertEqual(r.returncode,2,r.stderr)
            self.assertIn("--accept-model-terms",r.stderr)
