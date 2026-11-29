import json
from pathlib import Path
import tempfile
import unittest
from test_local_llm_pilot import GOOD
import local_llm_pilot as pilot
import local_llm_review as review


class Review(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        root=Path(self.tmp.name)
        def api(path,payload=None):
            if path=="/api/tags":
                return {"models":[{"name":"qwen:local","digest":"a"*64},
                                  {"name":"gemma:local","digest":"b"*64}]}
            if path=="/api/ps":
                return {"models":[]}
            return {"done":True,"done_reason":"stop","model":payload["model"],"response":json.dumps(GOOD)}
        self.out=pilot.run(api,["qwen:local","gemma:local"],"llm-test",root,lambda:None)

    def test_review(self):
        report=review.verify(self.out)
        self.assertEqual(len(report["models"]),2)
        self.assertIsNone(report["scores"])
        self.assertFalse(report["production_enabled"])
        text=review.markdown(report)
        self.assertIn("qwen:local",text)
        self.assertIn("Gemma".lower(),text.lower())
        self.assertIn("Score: ___",text)

    def test_missing_completion(self):
        (self.out/"complete.json").unlink()
        with self.assertRaises(ValueError):
            review.verify(self.out)

    def test_tamper(self):
        p=self.out/"candidate-01.json"
        d=json.loads(p.read_text())
        d["candidate"]["world_designer"]["proposal"]="changed"
        p.write_text(json.dumps(d))
        with self.assertRaises(ValueError):
            review.verify(self.out)

    def test_extra(self):
        (self.out/"extra.json").write_text("{}")
        with self.assertRaises(ValueError):
            review.verify(self.out)

    def test_embedded_fence(self):
        report=review.verify(self.out)
        report["models"][0]["candidate"]["world_designer"]["proposal"]="a ```` b"
        self.assertIn("`````text",review.markdown(report))
