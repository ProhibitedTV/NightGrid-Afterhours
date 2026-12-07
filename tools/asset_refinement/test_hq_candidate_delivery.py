import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"lighting/automation"))
from deliver_hq_candidate import inventory, selection, relative_name, deliver
from run_hq_campaign import sha, verify_furnished, PUBLIC_RECEPTION_PARTS, FURNISHED_INVENTORY, FURNISHED_SCENE

class TestMatchedDelivery(unittest.TestCase):
    def fixture(self, root):
        def put(name, value):
            path=root/name
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_bytes(value if isinstance(value,bytes) else json.dumps(value).encode())
            return sha(path)
        assets={"assets/desk.glb":put("assets/desk.glb",b"mesh"),
                "assets/desk.glb.import":put("assets/desk.glb.import",b"preset"),
                "tools/lighting/validate_synaxis_workfloor.gd":put("tools/lighting/validate_synaxis_workfloor.gd",b"validate"),
                "addons/nightgrid_bake/pilot_plugin.gd":put("addons/nightgrid_bake/pilot_plugin.gd",b"never delivered")}
        scene="scenes/synaxis/workfloor.tscn"
        outputs=[]
        for name, value in [("workfloor.tscn",b"scene"),("workfloor.exr",b"atlas"),("workfloor.lmbake",b"binding")]:
            outputs.append({"file":name,"bytes":len(value),"sha256":put("scenes/synaxis/"+name,value)})
        put("inputs.json",{"profile":"synaxis-workfloor","level":1,"scene":scene,"dependencies":assets,"receivers":12,"probes":4})
        put("validated-bake.json",{"outputs":outputs})
        put("bake-result.json",{})
        return root

    def test_complete_hierarchy_not_plugin(self):
        with tempfile.TemporaryDirectory() as d:
            root=self.fixture(Path(d))
            files, mutable, inputs=inventory(root)
            self.assertIn("scenes/synaxis/workfloor.tscn", files)
            self.assertIn("scenes/synaxis/workfloor.exr", files)
            self.assertIn("scenes/synaxis/workfloor.lmbake", files)
            self.assertIn("assets/desk.glb",files)
            self.assertNotIn("addons/nightgrid_bake/pilot_plugin.gd",files)
            self.assertEqual(mutable,[])
            self.assertEqual(inputs["receivers"],12)

    def test_furnished_delivery_keeps_matched_nested_receiver_scene(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)
            def put(name, value):
                path=root/name
                path.parent.mkdir(parents=True,exist_ok=True)
                path.write_bytes(value if isinstance(value,bytes) else json.dumps(value).encode())
                return sha(path)
            receivers={f"Desk{i}":{"source":f"Desk{i}"} for i in range(115)}
            receivers.update({f"Public{i}":{"source":f"Reception_{part}_{i}"} for i,part in enumerate(PUBLIC_RECEPTION_PARTS)})
            report={"status":"unbaked-candidate","receivers":receivers,"reception_count":19}
            deps={FURNISHED_INVENTORY:put(FURNISHED_INVENTORY,report),
                  FURNISHED_SCENE:put(FURNISHED_SCENE,b"nested receiver scene"),
                  "assets/chair.jpg":put("assets/chair.jpg",b"texture"),
                  "tools/lighting/validate_synaxis_campus.gd":put("tools/lighting/validate_synaxis_campus.gd",b"validator")}
            outputs=[]
            for name,value in [("ground_envelope.tscn",b"matched root"),("ground_envelope.exr",b"atlas"),("ground_envelope.lmbake",b"binding")]:
                outputs.append({"file":name,"bytes":len(value),"sha256":put("scenes/synaxis/"+name,value)})
            inputs={"profile":"synaxis-campus","experiment":"architectural-furnished","scene":"scenes/synaxis/ground_envelope.tscn","receivers":348,"probes":14,"furniture_inventory":receivers,"dependencies":deps}
            put("inputs.json",inputs)
            put("validated-bake.json",{"outputs":outputs})
            put("bake-result.json",{})
            self.assertEqual(verify_furnished(root,inputs),report)
            files,_,_=inventory(root)
            self.assertEqual(files[FURNISHED_SCENE],deps[FURNISHED_SCENE])
            self.assertEqual(files[FURNISHED_INVENTORY],deps[FURNISHED_INVENTORY])
            self.assertIn("scenes/synaxis/ground_envelope.lmbake",files)
            self.assertIn("assets/chair.jpg",files)
            (root/FURNISHED_SCENE).write_bytes(b"unmatched")
            with self.assertRaises(ValueError):
                inventory(root)
            with self.assertRaises(ValueError):
                verify_furnished(root,inputs)

    def test_tampered_atlas_or_mesh_fails(self):
        for target in ("scenes/synaxis/workfloor.exr","assets/desk.glb"):
            with tempfile.TemporaryDirectory() as d:
                root=self.fixture(Path(d))
                (root/target).write_bytes(b"wrong")
                with self.assertRaises(ValueError):
                    inventory(root)

    def test_import_metadata_and_path_safety(self):
        with tempfile.TemporaryDirectory() as d:
            root=self.fixture(Path(d))
            (root/"assets/desk.glb.import").write_bytes(b"reimported")
            self.assertEqual(inventory(root)[1],["assets/desk.glb.import"])
        self.assertEqual(relative_name(r"assets\desk.glb"),"assets/desk.glb")
        for name in ("../x","/x","C:/x","assets/../x"):
            with self.assertRaises(ValueError):
                relative_name(name)

    def test_rejected_job_cannot_be_delivered(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)
            rev="a"*40
            (root/"campaign.json").write_text(json.dumps({"schema":2,"pins":{"revision":rev},"jobs":[{"id":"floor-1","status":"quality-rejected"}]}))
            with self.assertRaises(ValueError):
                selection(root,"floor-1",rev)

    def test_fresh_delivery_never_copies_plugin(self):
        with tempfile.TemporaryDirectory() as d:
            base=Path(d)
            campaign=base/"campaign"
            project=campaign/"floor-1-attempt"
            project.mkdir(parents=True)
            self.fixture(project)
            godot=base/"godot.exe"
            godot.write_bytes(b"engine")
            out=base/"review"
            job={"floor":1,"archive_sha256":"archive","inputs_sha256":sha(project/"inputs.json")}
            pins={"godot_sha256":sha(godot)}
            def fake_execute(engine,dest,profile):
                self.assertFalse((dest/"addons").exists())
                self.assertIn("enabled=PackedStringArray()", (dest/"project.godot").read_text())
                (dest/"validate.log").write_text("WORKFLOOR_INPUT PASS")
            with patch("deliver_hq_candidate.subprocess.check_output",return_value="a"*40), patch("deliver_hq_candidate.subprocess.run"), patch("deliver_hq_candidate.selection",return_value=(project,job,pins)), patch("deliver_hq_candidate.execute",side_effect=fake_execute):
                report=deliver(campaign,"floor-1","a"*40,godot,out)
            self.assertEqual(report["status"],"matched-review-only")
            self.assertEqual(report["runtime_promotion"],"not-approved")
            self.assertTrue((out/"delivery.json").is_file())
