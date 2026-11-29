import json
from pathlib import Path
import tempfile
import unittest
import bootstrap_voice_cache as b


class BootstrapVoice(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name)
        self.pins={r:{"repo":r,"revision":"a"*40} for r in b.ALLOWANCE}
        self.downloads=[]
    def make(self,role):
        d=self.root/role
        d.mkdir(exist_ok=True)
        (d/"config.json").write_text("{}")
        if role=="asr":
            for name in ("model.bin","tokenizer.json"):
                (d/name).write_bytes(b"x")
        else:
            (d/"model.safetensors").write_bytes(b"x")
        return d
    def snapshot(self,rec,offline):
        role=rec["repo"]
        if not offline:
            self.downloads.append(role)
            return self.make(role)
        d=self.root/role
        return d if d.exists() else None
    def test_reuse_missing_only(self):
        self.make("base")
        report=b.provision(self.pins,["base","asr"],self.snapshot,lambda:100*b.GIB)
        self.assertEqual(self.downloads,["asr"])
        self.assertEqual(report["base"]["state"],"essential-files-present")
        b.provision(self.pins,["base","asr"],self.snapshot,lambda:100*b.GIB)
        self.assertEqual(self.downloads,["asr"])
    def test_partial_and_low_storage(self):
        d=self.root/"design"
        d.mkdir()
        (d/"config.json").write_text("{}")
        (d/"model.safetensors.index.json").write_text(json.dumps({"weight_map":{"x":"part.safetensors"}}))
        self.assertFalse(b.model_files("design",d))
        with self.assertRaises(ValueError):
            b.provision(self.pins,["design"],self.snapshot,lambda:30*b.GIB)
        self.assertEqual(self.downloads,[])
        (d/"part.safetensors").write_bytes(b"x")
        self.assertTrue(b.model_files("design",d))
    def test_read_only_inventory(self):
        result=b.inspect(self.pins,["asr"],self.snapshot)
        self.assertEqual(result["asr"]["state"],"missing-or-incomplete")
        self.assertEqual(self.downloads,[])
