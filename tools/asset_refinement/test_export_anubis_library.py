import json
from pathlib import Path
import tempfile
import unittest
import export_anubis_library as lib

class IntakeTests(unittest.TestCase):
    def test_mesh_intake_and_reject_corruption(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            nas = root/"nas"
            sig = "a"*64
            folder = nas/"refined-fixture"/"asset.v1"/sig
            folder.mkdir(parents=True)
            outputs = {}
            files = {}
            for name in lib.MESHES:
                p = folder/name
                p.write_bytes(name.encode())
                outputs[name] = {"sha256":lib.sha(p)}
                files[name] = {**outputs[name],"vertices":3,"meshes":1,"surfaces":1}
            manifest = folder/"refinement.json"
            manifest.write_text(json.dumps({"candidate":"asset.v1","signature":sig,
                "status":"unapproved","outputs":outputs}))
            report = nas/"refined-fixture"/"godot-1024.json"
            report.write_text(json.dumps({"schema":1,"scope":"headless structural import only",
                "engine":{"version":"4.7.2.stable"},"rows":[{"candidate":"asset.v1",
                "signature":sig,"status":"import-passed","manifest_sha256":lib.sha(manifest),
                "files":files}]}))
            plan = lib.export(nas,"fixture",root/"out")
            self.assertEqual(plan["candidate_count"],1)
            self.assertFalse((root/"out").exists())
            (folder/"lod1.glb").write_bytes(b"tampered")
            entries,files,skipped = lib.inventory(nas,"fixture")
            self.assertFalse(entries)
            self.assertFalse(files)
            self.assertEqual(len(skipped),1)

if __name__ == "__main__":
    unittest.main()
