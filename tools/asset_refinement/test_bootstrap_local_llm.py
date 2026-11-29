from pathlib import Path
import tempfile
import unittest
import bootstrap_local_llm as b


class Bootstrap(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.store=Path(self.tmp.name)
        self.models={"qwen3.5:9b":"a"*64}
        self.pulls=[]
        self.busy=False
    def api(self,path):
        if path=="/api/ps":
            return {"models":[{}] if self.busy else []}
        return {"models":[{"name":n,"digest":d} for n,d in self.models.items()]}
    def pull(self,name):
        self.pulls.append(name)
        self.models[name]="b"*64
    def provision(self,space=100):
        return b.provision(self.api,b.DEFAULT,self.store,lambda _:space*b.GIB,self.pull)
    def test_plan_no_pull(self):
        self.assertEqual(b.plan(self.api,b.DEFAULT)["missing"],["gemma4:12b"])
        self.assertEqual(self.pulls,[])
    def test_missing_only_and_reuse(self):
        self.assertEqual(self.provision()["missing"],[])
        self.assertEqual(self.provision()["missing"],[])
        self.assertEqual(self.pulls,["gemma4:12b"])
        self.assertEqual(self.models["qwen3.5:9b"],"a"*64)
    def test_busy_and_reserve(self):
        self.busy=True
        with self.assertRaises(ValueError): self.provision()
        self.busy=False
        with self.assertRaises(ValueError): self.provision(30)
        self.assertEqual(self.pulls,[])
    def test_bad_identity(self):
        self.models["qwen3.5:9b"]="invalid"
        with self.assertRaises(ValueError): b.plan(self.api,b.DEFAULT)
    def test_mutating_existing(self):
        def bad(name):
            self.pull(name)
            self.models["qwen3.5:9b"]="c"*64
        with self.assertRaises(ValueError):
            b.provision(self.api,b.DEFAULT,self.store,lambda _:100*b.GIB,bad)
