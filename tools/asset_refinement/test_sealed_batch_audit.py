import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from sealed_batch_audit import audit,sealed_jobs,sha

class AuditTests(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name)/"visual-test"
        self.root.mkdir()
        self.catalog={"schema":1,"batch":"visual-test","variants":1,"assets":[
            {"id":"test.prop","kind":"prop","subject":"lamp","group":"test"},
            {"id":"material.stone","kind":"material","subject":"stone","group":"material"}]}
        self.seal()
        self.jobs=sealed_jobs(self.root)[1]

    def seal(self):
        data=json.dumps(self.catalog,sort_keys=True,separators=(",",":"))
        (self.root/"catalog.lock.json").write_text(json.dumps({"batch":"visual-test",
            "catalog":self.catalog,"sha256":hashlib.sha256(data.encode()).hexdigest()}))

    def populate(self):
        for job in self.jobs:
            folder=self.root/"candidates"/job["key"]
            folder.mkdir(parents=True)
            image=folder/"concept.png"
            image.write_bytes(b"image fixture")
            (folder/"image.json").write_text(json.dumps({"job":job,"sha256":sha(image)}))
            if job["kind"]=="prop":
                mesh=folder/"mesh.glb"
                mesh.write_bytes(b"mesh fixture")
                (folder/"mesh.json").write_text(json.dumps({"job":job,"sha256":sha(mesh),"input_sha256":sha(image)}))

    def test_complete_readonly(self):
        self.populate()
        before={p:p.read_bytes() for p in self.root.rglob("*") if p.is_file()}
        r=audit(self.root,sha(self.root/"catalog.lock.json"))
        self.assertEqual((r["images_verified"],r["meshes_verified"],r["complete"]),(2,1,True))
        self.assertEqual(before,{p:p.read_bytes() for p in self.root.rglob("*") if p.is_file()})

    def test_missing_not_complete(self):
        r=audit(self.root)
        self.assertFalse(r["complete"])
        self.assertEqual(r["rows"][0]["mesh"],"blocked-by-image")

    def test_corrupt_image_blocks_mesh(self):
        self.populate()
        (self.root/"candidates/test.prop.v1/concept.png").write_bytes(b"tampered")
        r=audit(self.root)
        self.assertEqual((r["rows"][0]["image"],r["rows"][0]["mesh"]),("invalid","blocked-by-image"))

    def test_wrong_mesh_source(self):
        self.populate()
        p=self.root/"candidates/test.prop.v1/mesh.json"
        row=json.loads(p.read_text())
        row["input_sha256"]="a"*64
        p.write_text(json.dumps(row))
        self.assertEqual(audit(self.root)["rows"][0]["mesh"],"invalid")

    def test_expected_lock_mismatch(self):
        with self.assertRaisesRegex(ValueError,"lock file hash mismatch"):
            audit(self.root,"a"*64)

    def test_unexpected_candidate(self):
        self.populate()
        (self.root/"candidates/unknown.v1").mkdir()
        r=audit(self.root)
        self.assertEqual(r["unexpected_entries"],["unknown.v1"])
        self.assertFalse(r["complete"])

    def test_duplicate_lock_keys_rejected(self):
        p=self.root/"catalog.lock.json"
        raw=p.read_text()
        p.write_text('{"batch":"visual-test",'+raw[1:])
        with self.assertRaisesRegex(ValueError,"Duplicate JSON key"):
            audit(self.root)

    def test_symlink_parent_rejected(self):
        alias=self.root.parent/"alias"
        alias.symlink_to(self.root.parent,target_is_directory=True)
        with self.assertRaisesRegex(ValueError,"canonical batch path"):
            audit(alias/self.root.name)

    def test_oversized_lock_rejected_before_hashing(self):
        from unittest.mock import patch
        p=self.root/"catalog.lock.json"
        with p.open("wb") as f:
            f.truncate(16*1024**2+1)
        with patch("sealed_batch_audit.sha",side_effect=AssertionError("must not hash")):
            with self.assertRaisesRegex(ValueError,"Oversized sealed catalog"):
                audit(self.root)
