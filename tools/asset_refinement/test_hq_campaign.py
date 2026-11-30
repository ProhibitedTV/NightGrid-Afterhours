import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"lighting/automation"))
from run_hq_campaign import JOBS,checked,save,load,evidence,package,sha,campaign_jobs,verify_furnished,FURNISHED_INVENTORY,FURNISHED_SCENE,PUBLIC_RECEPTION_PARTS,PUBLIC_RECEPTION_SOURCES,import_furnished_checkout
import struct
import zlib
import zipfile
from unittest.mock import patch

class TestHQCampaign(unittest.TestCase):
    def test_scope(self):
        self.assertEqual(len(JOBS),8)
        self.assertEqual([n for _,n in JOBS],[0,0,-1,1,2,3,4,13])
        self.assertEqual(len({key for key,_ in JOBS}),8)
    def test_opt_in_furnished_scope(self):
        self.assertEqual(campaign_jobs(),JOBS)
        self.assertEqual(campaign_jobs(True),JOBS+[("architectural-furnished",0)])
        self.assertEqual(len(JOBS),8)

    def test_furnished_inventory_gate(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d).resolve()
            scene=root/FURNISHED_SCENE
            scene.parent.mkdir(parents=True)
            scene.write_text("matched receiver scene")
            inventory=root/FURNISHED_INVENTORY
            receivers={f"Desk{i}":{"source":f"Desk{i}"} for i in range(115)}
            receivers.update({f"Public{i}":{"source":f"Reception_{part}_{i}"} for i,part in enumerate(PUBLIC_RECEPTION_PARTS)})
            report={"status":"unbaked-candidate","receivers":receivers,"reception_count":19}
            save(inventory,report)
            inputs={"experiment":"architectural-furnished","profile":"synaxis-campus","receivers":348,"probes":14,"furniture_inventory":receivers.copy(),"dependencies":{FURNISHED_INVENTORY:sha(inventory),FURNISHED_SCENE:sha(scene)}}
            self.assertEqual(verify_furnished(root,inputs),report)
            scene.write_text("wrong scene")
            with self.assertRaises(ValueError):
                verify_furnished(root,inputs)
            scene.write_text("matched receiver scene")
            self.assertEqual(len(PUBLIC_RECEPTION_SOURCES),19)
            original=receivers["Public0"].copy()
            receivers["Public0"]={"source":"Reception_SecurityScreen_0"}
            save(inventory,report)
            inputs["furniture_inventory"]=receivers.copy()
            inputs["dependencies"][FURNISHED_INVENTORY]=sha(inventory)
            with self.assertRaises(ValueError):
                verify_furnished(root,inputs)
            receivers["Public0"]=original
            del receivers["Desk0"]
            save(inventory,report)
            inputs["furniture_inventory"]=receivers.copy()
            inputs["dependencies"][FURNISHED_INVENTORY]=sha(inventory)
            with self.assertRaises(ValueError):
                verify_furnished(root,inputs)

    def test_import_log_rejects_parse_errors(self):
        with tempfile.TemporaryDirectory() as d:
            log=Path(d)/"import.log"
            def failed_import(*args,**kwargs):
                kwargs["stdout"].write("SCRIPT ERROR: parse failed")
            with patch("run_hq_campaign.subprocess.run",side_effect=failed_import):
                with self.assertRaises(ValueError):
                    import_furnished_checkout(Path("godot"),log)
            self.assertIn("parse failed",log.read_text())
            good=Path(d)/"good.log"
            def ok(*args,**kwargs):
                kwargs["stdout"].write("Import complete")
            with patch("run_hq_campaign.subprocess.run",side_effect=ok):
                import_furnished_checkout(Path("godot"),good)
            self.assertTrue(good.is_file())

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

    def fixture(self, root, rejected=False):
        def put(name, value):
            path=root/name
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_bytes(value if isinstance(value,bytes) else json.dumps(value).encode())
            return sha(path)
        def png(rgb):
            def chunk(kind,data):
                return struct.pack(">I",len(data))+kind+data+struct.pack(">I",zlib.crc32(kind+data))
            raw=(b"\x00"+bytes(rgb)*1920)*1080
            return b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",1920,1080,8,2,0,0,0))+chunk(b"IDAT",zlib.compress(raw))+chunk(b"IEND",b"")
        inv=put("receiver_inventory.json",{"receivers":{"A":{}}})
        script="tools/lighting/capture_synaxis_workfloor.gd"
        capture=put(script,b"script")
        scene="scenes/synaxis/workfloor.tscn"
        scene_hash=put(scene,b"baked")
        inputs={"profile":"synaxis-workfloor","scene":scene,"receivers":1,"probes":1,"level":1,"experiment":"workfloor-static","unbaked_scene_sha256":"staged","dependencies":{"receiver_inventory.json":inv,script:capture}}
        put("inputs.json",inputs)
        result={"status":"candidate-only","scene":scene,"users":1,"renderer":"forward_plus","quality":"high"}
        put("bake-result.json",result)
        views={}
        values={"baked":.01 if rejected else .25,"realtime_only":.01,"visibility_control":1.0}
        for mode,value in values.items():
            digest=put("evidence/A_"+mode+".png",png((round(value*255),)*3))
            views[mode]={"sha256":digest,"lower":value,"center":value}
        report={"receivers":1,"driver":"vulkan","adapter":"NVIDIA GeForce RTX 3060","godot":"4.7.2.stable","experiment":"workfloor-static","level":1,"inventory_sha256":inv,"capture_script_sha256":capture,"staged_scene_sha256":"staged","baked_scene_sha256":scene_hash,"minimum_lower_gain":1/255,"rejected":["A"] if rejected else [],"probes":{"A":{"views":views,"lower_gain":values["baked"]-.01,"visibility_ok":True}}}
        put("evidence/diagnostic.json",report)
        outputs=[]
        for name,body in [("workfloor.tscn",b"baked"),("workfloor.exr",b"atlas"),("workfloor.lmbake",b"binding")]:
            digest=put("scenes/synaxis/"+name,body)
            outputs.append({"file":name,"bytes":len(body),"sha256":digest})
        if not rejected:
            put("evidence/pilot.json",report)
            put("validated-bake.json",{"status":"candidate-only","result":result,"evidence":"evidence","outputs":outputs})

    def test_package_accepted_and_tampered_capture(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)/"attempt"
            root.mkdir()
            self.fixture(root)
            archive=package(root,"validated-candidate")
            with zipfile.ZipFile(archive) as z:
                self.assertIsNone(z.testzip())
                self.assertIn("evidence/A_baked.png",z.namelist())
            (root/"evidence/A_baked.png").write_bytes(b"wrong")
            with self.assertRaises(ValueError):
                evidence(root,"validated-candidate")

    def test_quality_rejection_is_not_success(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)/"attempt"
            root.mkdir()
            self.fixture(root,rejected=True)
            self.assertTrue(package(root,"quality-rejected").exists())
            with self.assertRaises(ValueError):
                evidence(root,"validated-candidate")

    def test_reject_changed_inventory_and_nan(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)/"attempt"
            root.mkdir()
            self.fixture(root)
            diagnostic=root/"evidence/diagnostic.json"
            report=load(diagnostic)
            report["probes"]["A"]["lower_gain"]=float("nan")
            save(diagnostic,report)
            with self.assertRaises(ValueError):
                evidence(root,"validated-candidate")
            self.fixture(root)
            (root/"receiver_inventory.json").write_text("{}")
            with self.assertRaises(ValueError):
                evidence(root,"validated-candidate")
