from pathlib import Path
import json
import tempfile
import unittest
import bootstrap_music_checkpoints as b


class MusicBootstrap(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name)
        self.calls=[]
    def make(self,path):
        path.mkdir(parents=True,exist_ok=True)
        (path/"model.safetensors").write_bytes(b"fixture")
    def download(self,repo,revision,work,patterns):
        self.calls.append((repo,revision,patterns))
        self.make(work/patterns[0].split("/")[0] if patterns else work)
    def provision(self,space=100):
        return b.provision(self.root,"studio",lambda _:"a"*40,self.download,lambda _:space*b.GIB)
    def test_missing_only(self):
        self.make(self.root/"vae")
        before=(self.root/"vae/model.safetensors").read_bytes()
        result=self.provision()
        self.assertEqual(len(self.calls),3)
        self.assertTrue(all(r["state"]=="primary-weights-present" for r in result))
        self.provision()
        self.assertEqual(len(self.calls),3)
        self.assertEqual((self.root/"vae/model.safetensors").read_bytes(),before)
    def test_read_only_and_partial(self):
        self.assertEqual(len(b.plan(self.root,"studio")),4)
        self.assertEqual(list(self.root.iterdir()),[])
        (self.root/"vae").mkdir()
        with self.assertRaises(ValueError):
            self.provision()
        self.assertEqual(self.calls,[])
    def test_reserve(self):
        with self.assertRaises(ValueError):
            self.provision(25)
        self.assertEqual(self.calls,[])
    def test_shard_validation(self):
        folder=self.root/"vae"
        self.make(folder)
        (folder/"model.safetensors.index.json").write_text(json.dumps({"weight_map":{"a":"missing.safetensors"}}))
        self.assertFalse(b.weights_present(folder))
        (folder/"missing.safetensors").write_bytes(b"fixture")
        self.assertTrue(b.weights_present(folder))
