import json
from pathlib import Path
import tempfile
import unittest
import zipfile
from review_packet import digest, export
from verify_review_packet import verify


class ReviewPacketTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        root = Path(self.tmp.name)
        self.refined, self.previews = root/"refined", root/"previews"
        self.refined.mkdir()
        self.previews.mkdir()
        self.out = root/"packet.zip"
        self.key, self.sig, self.pid = "synaxis.test.v1", "a"*64, "b"*64
        glb = "c"*64
        manifest = {"candidate": self.key, "settings": {"bake_size": 1024},
                    "outputs": {"lod0.glb": {"sha256": glb}}}
        self.manifest = self.refined/self.key/self.sig/"refinement.json"
        rh = self.put(self.manifest, manifest)
        ph = self.put(self.previews/self.key/self.pid/"preview.json",
                      {"status":"review-only", "settings":{"candidate":self.key,
                      "refinement":self.sig, "manifest_sha256":rh, "glb_sha256":glb}})
        self.put(self.refined/"review-1024.json",
                 {"schema":1,"status":"unapproved","bake_size":1024,
                  "rows":[{"candidate":self.key,"status":"review-required",
                           "versions":[{"signature":self.sig,"manifest_sha256":rh}]}]})
        index = self.put(self.previews/"review-1024.json",
                         {"schema":1,"scope":"Blender preview only","partial":False,
                          "rows":[{"candidate":self.key,"refinement":self.sig,"preview":self.pid,
                                   "status":"review-only","manifest_sha256":ph}]})
        sheet_dir = self.previews/("sheets-"+index)
        sheet_dir.mkdir()
        self.page = sheet_dir/"page-001.jpg"
        self.page.write_bytes(b"synthetic sheet bytes")
        self.put(sheet_dir/"index.json", {"source_sha256":index,"scope":"review-only",
                 "pages":{"page-001.jpg":digest(self.page.read_bytes())}})

    def put(self, path, obj):
        path.parent.mkdir(parents=True, exist_ok=True)
        data = json.dumps(obj).encode()
        path.write_bytes(data)
        return digest(data)

    def test_export_and_exclusive_destination(self):
        index = export(self.refined,self.previews,1024,self.out)
        self.assertEqual(index["versions"],1)
        with zipfile.ZipFile(self.out) as z:
            self.assertIsNone(z.testzip())
            for name, sha in index["files"].items():
                self.assertEqual(digest(z.read(name)),sha)
            self.assertNotIn("approval.json",z.namelist())
        with self.assertRaises(FileExistsError):
            export(self.refined,self.previews,1024,self.out)

    def test_tampered_page(self):
        self.page.write_bytes(b"changed")
        with self.assertRaisesRegex(ValueError,"hash mismatch"):
            export(self.refined,self.previews,1024,self.out)
        self.assertFalse(self.out.exists())

    def test_stale_refinement(self):
        self.manifest.write_bytes(b"{}")
        with self.assertRaisesRegex(ValueError,"hash mismatch"):
            export(self.refined,self.previews,1024,self.out)
        self.assertFalse(self.out.exists())

    def test_size_limit(self):
        with self.assertRaisesRegex(ValueError,"size limit"):
            export(self.refined,self.previews,1024,self.out,10)
        self.assertFalse(self.out.exists())

    def test_no_write_into_input(self):
        with self.assertRaisesRegex(ValueError,"separate"):
            export(self.refined,self.previews,1024,self.refined/"packet.zip")

    def test_read_only_verification(self):
        export(self.refined,self.previews,1024,self.out)
        before=self.out.read_bytes()
        result=verify(self.out)
        self.assertEqual((result["versions"],result["pages"]),(1,1))
        self.assertEqual(self.out.read_bytes(),before)

    def rewrite(self, fn):
        with zipfile.ZipFile(self.out) as z:
            files={n:z.read(n) for n in z.namelist()}
        fn(files)
        with zipfile.ZipFile(self.out,"w") as z:
            for name,data in files.items():
                z.writestr(name,data)

    def test_verify_tampered_payload(self):
        export(self.refined,self.previews,1024,self.out)
        self.rewrite(lambda f:f.update({"sheets/page-001.jpg":b"corrupt"}))
        with self.assertRaisesRegex(ValueError,"hash mismatch"):
            verify(self.out)

    def test_verify_unlisted_or_unsafe_member(self):
        export(self.refined,self.previews,1024,self.out)
        self.rewrite(lambda f:f.update({"../escape":b"unsafe"}))
        with self.assertRaisesRegex(ValueError,"unsafe"):
            verify(self.out)

    def test_verify_duplicate_member(self):
        import warnings
        export(self.refined,self.previews,1024,self.out)
        with warnings.catch_warnings():
            warnings.simplefilter("ignore",UserWarning)
            with zipfile.ZipFile(self.out,"a") as z:
                z.writestr("packet.json",b"{}")
        with self.assertRaisesRegex(ValueError,"Duplicate"):
            verify(self.out)

    def test_verify_size_bound(self):
        export(self.refined,self.previews,1024,self.out)
        with self.assertRaisesRegex(ValueError,"size limit"):
            verify(self.out,10)

    def test_verify_huge_version_count_is_bounded(self):
        export(self.refined,self.previews,1024,self.out)
        def corrupt(files):
            index=json.loads(files["packet.json"])
            index["versions"]=10**15
            files["packet.json"]=json.dumps(index).encode()
        self.rewrite(corrupt)
        with self.assertRaisesRegex(ValueError,"Manifest count mismatch"):
            verify(self.out)

    def rewrite_rehashed(self, name, edit):
        def change(files):
            data=json.loads(files[name])
            edit(data)
            files[name]=json.dumps(data).encode()
            packet=json.loads(files["packet.json"])
            packet["files"][name]=digest(files[name])
            files["packet.json"]=json.dumps(packet).encode()
        self.rewrite(change)

    def test_exact_candidate_lookup(self):
        export(self.refined,self.previews,1024,self.out)
        result=verify(self.out,candidates=[self.key])
        self.assertEqual(result["selected"][0]["candidate"],self.key)
        self.assertEqual(result["selected"][0]["refinement"],self.sig)
        self.assertEqual(result["selected"][0]["lod0_sha256"],"c"*64)
        with self.assertRaisesRegex(ValueError,"not present"):
            verify(self.out,candidates=["synaxis.test.v2"])

    def test_rehashed_refinement_index_mismatch(self):
        export(self.refined,self.previews,1024,self.out)
        self.rewrite_rehashed("refined/review-1024.json",
            lambda x:x["rows"][0]["versions"][0].update(manifest_sha256="d"*64))
        with self.assertRaisesRegex(ValueError,"Refinement index binding"):
            verify(self.out)

    def test_rehashed_preview_manifest_mismatch(self):
        export(self.refined,self.previews,1024,self.out)
        self.rewrite_rehashed("previews/review-1024.json",
            lambda x:x["rows"][0].update(manifest_sha256="d"*64))
        with self.assertRaisesRegex(ValueError,"Preview index binding"):
            verify(self.out)

    def test_rehashed_contact_sheet_index_mismatch(self):
        export(self.refined,self.previews,1024,self.out)
        self.rewrite_rehashed("sheets/index.json",lambda x:x.update(source_sha256="d"*64))
        with self.assertRaisesRegex(ValueError,"Contact sheet index binding"):
            verify(self.out)

    def sealed_raw_fixture(self):
        from hashlib import sha256
        raw=self.out.parent/"visual-test"
        raw.mkdir()
        # Keep the fixture's reviewed candidate ID and add a material-only job.
        catalog={"schema":1,"batch":"visual-test","variants":1,"assets":[
            {"id":self.key.removesuffix(".v1"),"kind":"prop","group":"test","subject":"fixture"},
            {"id":"material.test","kind":"material","group":"material","subject":"fixture"}]}
        identity=sha256(json.dumps(catalog,sort_keys=True,separators=(",",":")).encode()).hexdigest()
        self.put(raw/"catalog.lock.json",{"batch":"visual-test","catalog":catalog,"sha256":identity})
        p=self.refined/"review-1024.json"
        doc=json.loads(p.read_text())
        doc["rows"].append({"candidate":"material.test.v1","status":"no-complete-mesh"})
        self.put(p,doc)
        return raw

    def test_factory_packet_complete_and_exclusive(self):
        from pack_verified_review import pack
        raw=self.sealed_raw_fixture()
        result=pack(raw,self.refined,self.previews,self.out)
        self.assertEqual((result["prop_candidates"],result["versions"]),(1,1))
        self.assertEqual(result["archive_sha256"],digest(self.out.read_bytes()))
        with self.assertRaises(FileExistsError):
            pack(raw,self.refined,self.previews,self.out)

    def test_factory_packet_rejects_missing_prop(self):
        from pack_verified_review import pack
        raw=self.sealed_raw_fixture()
        p=self.refined/"review-1024.json"
        doc=json.loads(p.read_text())
        doc["rows"][0].update(status="pending-refinement",versions=[])
        self.put(p,doc)
        with self.assertRaisesRegex(ValueError,"Missing reviewed prop"):
            pack(raw,self.refined,self.previews,self.out)
        self.assertFalse(self.out.exists())
