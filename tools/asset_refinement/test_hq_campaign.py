import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"lighting/automation"))
from run_hq_campaign import JOBS,checked,save,load

class TestHQCampaign(unittest.TestCase):
    def test_scope(self):
        self.assertEqual(len(JOBS),8)
        self.assertEqual([n for _,n in JOBS],[0,0,-1,1,2,3,4,13])
        self.assertEqual(len({key for key,_ in JOBS}),8)
    def test_checkpoint_and_checksum(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d).resolve()
            p=root/"ledger.json"
            save(p,{"status":"staging"})
            save(p,{"status":"validated-candidate"})
            self.assertEqual(load(p)["status"],"validated-candidate")
            digest=hashlib.sha256(p.read_bytes()).hexdigest()
            self.assertEqual(checked(root,p.name,digest),p)
            p.write_text("{}")
            with self.assertRaises(ValueError):
                checked(root,p.name,digest)
    def test_reject_escape(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d).resolve()
            with self.assertRaises(ValueError):
                checked(root,"../missing.json")
