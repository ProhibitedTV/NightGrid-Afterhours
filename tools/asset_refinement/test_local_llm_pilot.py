import json
from pathlib import Path
import tempfile
import unittest
import local_llm_pilot as pilot

GOOD = {r: {"title":r, "proposal":"Place a weathered steel service cabinet against the brick wall and leave a clear two metre pedestrian route. Reuse the existing metal material atlas and limit collision to one simple box. Check the route against the player capsule before approval."} for r in pilot.ROLES}

class Pilot(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name)
        self.calls=[]
        self.busy=False
        self.reason="stop"
    def api(self,path,payload=None):
        self.calls.append((path,payload))
        if path=="/api/tags":
            return {"models":[{"name":"qwen:local","digest":"a"*64,"details":{"family":"qwen35"}},
                              {"name":"gemma:local","digest":"b"*64},
                              {"name":"remote:cloud","digest":"c"*64},
                              {"name":"remote:alias","digest":"d"*64,"remote_host":"cloud"}]}
        if path=="/api/ps":
            return {"models":[{}] if self.busy else []}
        return {"done":True,"done_reason":self.reason,"model":payload["model"],"response":json.dumps(GOOD)}
    def launch(self,names=None):
        return pilot.run(self.api,names or ["qwen:local","gemma:local"],"llm-test",self.root,lambda:None)
    def test_candidates(self):
        out=self.launch()
        contract=json.loads((out/"contract.json").read_text())
        for i in (1,2):
            c=json.loads((out/("candidate-%02d.json"%i)).read_text())
            self.assertEqual(c["candidate_sha256"],pilot.digest(GOOD))
            self.assertEqual(c["contract_sha256"],pilot.digest(contract))
            self.assertFalse(c["production_enabled"])
        self.assertTrue((out/"complete.json").is_file())
        self.assertTrue(all(p["keep_alive"]==0 for path,p in self.calls if path=="/api/generate"))
        payloads=[p for path,p in self.calls if path=="/api/generate"]
        self.assertIs(payloads[0]["think"],False)
        self.assertNotIn("think",payloads[1])
        self.assertEqual(contract["thinking_policy"],pilot.THINKING_POLICY)
        with self.assertRaises(FileExistsError):
            self.launch()
    def test_reject_cloud_busy(self):
        for name in ("remote:cloud","remote:alias","missing"):
            with self.assertRaises(ValueError):
                self.launch([name])
        self.busy=True
        with self.assertRaises(RuntimeError):
            self.launch()
        self.assertFalse(any(path=="/api/generate" for path,_ in self.calls))
    def test_incomplete(self):
        self.reason="length"
        with self.assertRaises(ValueError):
            self.launch()
        self.assertFalse((self.root/"Gen2/llm-pilots/llm-test/complete.json").exists())
    def test_heading_only_rejected(self):
        short = {r: {"title":r, "proposal":"The Midnight Shift Swap"} for r in pilot.ROLES}
        with self.assertRaisesRegex(ValueError,"Insufficient proposal substance"):
            pilot.validate(json.dumps(short))
        self.assertEqual(pilot.validate(json.dumps(short),substantive=False),short)
    def test_invalid_schema(self):
        for invalid in ({},dict(GOOD,unexpected={}),dict(GOOD,world_designer={"title":"x","proposal":"y"*601})):
            with self.assertRaises(ValueError):
                pilot.validate(json.dumps(invalid))
        with self.assertRaises(ValueError):
            pilot.validate('{"x":1,"x":2}')
