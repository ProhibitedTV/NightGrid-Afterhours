import json
from pathlib import Path
import tempfile
import types
import unittest
from unittest.mock import patch

import portable_llm_pilot as p
from test_local_llm_pilot import GOOD


class PortablePilot(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name)
        self.lock=self.root/"pilot.lock"
        self.calls=[]
    def api(self,path,payload=None):
        self.calls.append(path)
        if path=="/api/tags":
            return {"models":[{"name":"qwen:local","digest":"a"*64}]}
        if path=="/api/ps":
            return {"models":[]}
        return {"done":True,"done_reason":"stop","model":payload["model"],"response":json.dumps(GOOD)}
    def test_portable_run(self):
        with patch("portable_llm_pilot.storage",return_value=(self.root,lambda:None)):
            out=p.launch(["qwen:local"],"llm-test",self.root,self.api,self.lock)
        self.assertTrue((out/"complete.json").is_file())
        self.assertFalse(self.lock.exists())
        self.assertIn("/api/generate",self.calls)
    def test_lease_busy(self):
        self.lock.write_text("existing")
        with patch("portable_llm_pilot.storage",return_value=(self.root,lambda:None)):
            with self.assertRaises(FileExistsError):
                p.launch(["qwen:local"],"llm-test",self.root,self.api,self.lock)
        self.assertEqual(self.lock.read_text(),"existing")
        self.assertEqual(self.calls,[])
    def test_storage_guard(self):
        good=lambda _:types.SimpleNamespace(free=30*p.GIB)
        _,check=p.storage(self.root,repo=self.root/"repo",usage=good)
        check()
        with self.assertRaises(ValueError):
            p.storage(self.root,repo=self.root,usage=good)
        with self.assertRaises(ValueError):
            p.storage(self.root,repo=self.root/"repo",usage=lambda _:types.SimpleNamespace(free=20*p.GIB))
    def test_redirected_output(self):
        target=self.root/"other"
        target.mkdir()
        try:
            (self.root/"Gen2").symlink_to(target,target_is_directory=True)
        except (OSError,NotImplementedError):
            self.skipTest("Symlinks unavailable")
        with self.assertRaises(ValueError):
            p.storage(self.root,repo=self.root/"repo",usage=lambda _:types.SimpleNamespace(free=30*p.GIB))
