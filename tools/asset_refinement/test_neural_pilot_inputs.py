import json
from pathlib import Path
import tempfile
import unittest
from neural_pilot_inputs import CASES, FILES, digest, prepare


class PilotInputs(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.library = Path(self.tmp.name)/"Visual"
        self.out = self.library/"Gen2"/"paired"
        for _,key in CASES:
            folder = self.library/"visual-001"/"candidates"/key
            folder.mkdir(parents=True)
            (folder/"concept.png").write_bytes(key.encode())
            (folder/"mesh.glb").write_bytes((key+" mesh").encode())
            job = {"key":key,"kind":"prop"}
            image = {"job":job,"model":"SDXL","sha256":digest(folder/"concept.png")}
            mesh = {"job":job,"model":"TripoSR","sha256":digest(folder/"mesh.glb"),"input_sha256":image["sha256"]}
            for name,data in (("image.json",image),("mesh.json",mesh)):
                (folder/name).write_text(json.dumps(data))

    def test_pairs(self):
        prepare(self.library,self.out)
        record = json.loads((self.out/"cases.json").read_text())
        self.assertFalse(record["production_enabled"])
        self.assertEqual(len(record["cases"]),len(CASES))
        for row in record["cases"]:
            for name in FILES:
                self.assertEqual(digest(self.out/row["id"]/name),row["files"][name])
        with self.assertRaises(FileExistsError):
            prepare(self.library,self.out)

    def test_reject_tamper(self):
        (self.library/"visual-001"/"candidates"/CASES[0][1]/"concept.png").write_bytes(b"changed")
        with self.assertRaises(ValueError):
            prepare(self.library,self.out)
        self.assertFalse(self.out.exists())

    def test_no_batch_mutation(self):
        with self.assertRaises(ValueError):
            prepare(self.library,self.library/"visual-001"/"test")
