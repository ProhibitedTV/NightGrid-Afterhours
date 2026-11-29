import importlib.util
from pathlib import Path
import struct
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location("audit_texture_imports",Path(__file__).resolve().parents[1]/"tools/audit_texture_imports.py")
AUDIT = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(AUDIT)


class AuditTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)

    def put(self,name,data):
        path = self.root/name
        path.parent.mkdir(parents=True,exist_ok=True)
        path.write_bytes(data)
        return path

    def test_headers(self):
        png = b"\x89PNG\r\n\x1a\n"+struct.pack(">I",13)+b"IHDR"+struct.pack(">II",1024,512)
        self.assertEqual(AUDIT.dimensions(self.put("a.png",png)),(1024,512))
        self.assertIsNone(AUDIT.dimensions(self.put("bad.png",png[:20])))
        jpg = b"\xff\xd8\xff\xe0\x00\x04ab\xff\xc0\x00\x0b\x08"+struct.pack(">HH",512,1024)+b"\x01\x01\x11\x00"
        self.assertEqual(AUDIT.dimensions(self.put("a.jpg",jpg)),(1024,512))
        self.assertIsNone(AUDIT.dimensions(self.put("bad.jpg",b"\xff\xd8\xff\xe0\x00\x01")))

    def test_mips_and_blocks(self):
        self.assertEqual(AUDIT.mip_bytes(4,4,True),84)
        self.assertEqual(AUDIT.mip_bytes(4,4,True,block=True),48)
        self.assertEqual(AUDIT.mip_bytes(5,3,False,block=True),32)
        self.assertEqual(AUDIT.mip_bytes(1,7,True),44)

    def test_provenance(self):
        raw = b"\x89PNG\r\n\x1a\n"+struct.pack(">I",13)+b"IHDR"+struct.pack(">II",128,64)
        names = ["assets/pbr/a_nor_gl.png","assets/models/local.png","assets/pbr/unknown.png","docs/ignore.png"]
        for name in names:
            self.put(name,raw)
        cfg = b'[remap]\nimporter="texture"\n[params]\ncompress/mode=0\ncompress/normal_map=1\nmipmaps/generate=true\nmipmaps/limit=-1\nprocess/size_limit=0\n'
        self.put(names[0]+".import",cfg)
        self.put(names[1]+".import",cfg.replace(b"mipmaps/generate=true",b"mipmaps/generate=false"))
        report = AUDIT.census(self.root,names+[names[0]+".import","assets/missing.png"])
        self.assertEqual(report["source_count"],3)
        self.assertEqual(report["tracked_sidecar_count"],1)
        self.assertEqual(report["local_settings_count"],1)
        self.assertEqual(report["unknown_settings_count"],1)
        self.assertEqual(report["compression_review_count"],2)
        self.assertEqual(report["mipmap_review_count"],1)
        self.assertEqual(report["missing_sources"],["assets/missing.png"])
        rows = {r["path"]:r for r in report["rows"]}
        self.assertTrue(rows[names[0]]["normal_hint"])
        self.assertEqual(rows[names[0]]["settings_origin"],"tracked")
        self.assertIsNone(rows[names[2]]["hypothetical_storage"])
        self.assertNotIn("review_gpu_compression",rows[names[2]]["flags"])


if __name__ == "__main__":
    unittest.main()
