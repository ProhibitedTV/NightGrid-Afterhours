import tempfile
from pathlib import Path
import unittest
from unittest.mock import patch
import setup_art_department as setup

class SetupEntry(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name)
    def add(self,worker,content=""):
        path=self.root/setup.LANES[worker][0]
        path.parent.mkdir(parents=True,exist_ok=True)
        path.write_text(content)
    def test_inventory_no_create(self):
        report=setup.inventory(self.root,gpu=lambda:[])
        self.assertEqual(report["workers"]["llm"]["state"],"not-integrated")
        self.assertEqual(list(self.root.iterdir()),[])
        self.assertFalse(report["production_enabled"])
    def test_legacy_worker_is_not_setup(self):
        self.add("visual")
        self.add("sfx")
        report=setup.inventory(self.root,gpu=lambda:[])
        for worker in ("visual","sfx"):
            self.assertEqual(report["workers"][worker]["state"],"setup-not-integrated")
            with self.assertRaises(ValueError):
                setup.command(self.root,worker,None,[])
    def test_explicit_argv(self):
        self.add("llm")
        cmd=setup.command(self.root,"llm",None,["--model-store","path with spaces"])
        self.assertIn("--install-missing",cmd)
        self.assertIn("--local-idle-confirmed",cmd)
        self.assertEqual(cmd[-2:],["--model-store","path with spaces"])
        with self.assertRaises(ValueError):
            setup.command(self.root,"llm",None,["--execute"])
    def test_dedicated_environment(self):
        self.add("voice")
        with self.assertRaises(ValueError):
            setup.command(self.root,"voice",None,[])
    def test_no_mount_fallback(self):
        with patch("setup_art_department.os.path.ismount",return_value=False),patch.object(Path,"is_dir",return_value=True):
            self.assertEqual(setup.disk("/mnt/z/Visual")["state"],"not-mounted")
