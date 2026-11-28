import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from types import SimpleNamespace
from unittest.mock import patch
import run_production as production
from render_inventory import block_mips


class ProductionTests(unittest.TestCase):
    def test_plan(self):
        plan = production.build_plan("render-001", "/native/godot.exe", "full")
        self.assertEqual(tuple(plan), production.STAGES)
        self.assertIn("--profile", plan["music"][0])
        self.assertEqual(plan["visual"][1]["ANUBIS_BAKE_AO"], "1")
        self.assertEqual(plan["visual"][1]["ANUBIS_PROJECT_NORMALS"], "1")
        self.assertIn("synaxis-ground", plan["synaxis-ground"][0])
        self.assertIn("reception", plan["reception"][0])
        self.assertIn("1024",plan["environments"][0])
        self.assertIn("environment_candidates.py",plan["environments"][0][1])
        self.assertIn("postmusic-render-001", plan["characters"][0])
        self.assertEqual(plan["visual_detail"][1]["ANUBIS_BATCH"],"visual-coastal-detail-001")
        self.assertTrue(plan["visual_detail"][1]["ANUBIS_VISUAL_CATALOG"].endswith("catalog_coastal_detail.json"))
        self.assertIn("review_detail",plan)

    def test_status_and_order(self):
        self.assertLess(production.STAGES.index("district_buildings"),production.STAGES.index("visual"))
        self.assertLess(production.STAGES.index("visual_detail"),production.STAGES.index("evidence"))
        with tempfile.TemporaryDirectory() as tmp:
            run=Path(tmp)/"render-001"
            self.assertEqual(production.status(run)["status"],"not-started")
            self.assertFalse(run.exists())
            run.mkdir()
            entries={n:{"status":"pending"} for n in production.STAGES}
            entries["music"]={"status":"completed"}
            entries["layouts"]={"status":"running","log":"layouts-1.log"}
            (run/"production.json").write_text(json.dumps({"signature":{"stages":production.STAGES,"source":"fixture"},"entries":entries}))
            (run/"PAUSE").touch()
            report=production.status(run)
            self.assertEqual(report["completed"],1)
            self.assertEqual(report["current_stage"],"layouts")
            self.assertEqual(report["current_log"],"layouts-1.log")
            self.assertTrue(report["pause_requested"])

    def test_music_hashes(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            rows = []
            for i in range(48):
                name = f"{i}.wav"
                raw = str(i).encode()
                (root / name).write_bytes(raw)
                rows.append({"file": name, "sha256": hashlib.sha256(raw).hexdigest()})
            (root / "manifest.json").write_text(json.dumps({"candidates": rows}))
            self.assertTrue(production.music_complete(root))
            (root / "1.wav").write_bytes(b"corrupt")
            self.assertFalse(production.music_complete(root))

    def test_mips(self):
        self.assertEqual(block_mips(4,4,8),24)
        self.assertEqual(block_mips(1,1,16),16)
        self.assertEqual(block_mips(5,3,8),32)

    def test_rejected_lighting_continues_and_resume_rebuilds_evidence(self):
        with tempfile.TemporaryDirectory() as tmp:
            nas = Path(tmp)
            run = nas / "Visual/ProductionRuns/recovery"
            codes = {"synaxis-ground": production.LIGHTING_REJECTED_EXIT}
            self.assertEqual(self.dispatch_fixture(nas, codes), production.LIGHTING_REJECTED_EXIT)
            report = production.status(run)
            self.assertEqual(report["status"], "partial")
            self.assertEqual(report["deferred_stages"], ["synaxis-ground"])
            for name in ("visual", "visual_detail", "inventory", "review_packet", "review_detail", "evidence", "dashboard"):
                self.assertEqual(report["entries"][name]["status"], "completed")
            self.assertEqual((run / "candidate-index.json").read_text(), "partial")
            ledger = run / "production.json"
            before = ledger.read_bytes()
            with self.assertRaisesRegex(RuntimeError, "Run inputs changed"):
                self.dispatch_fixture(nas, {}, source="different-source")
            self.assertEqual(ledger.read_bytes(), before)
            self.assertEqual(self.dispatch_fixture(nas, {}), 0)
            resumed = production.status(run)
            self.assertEqual(resumed["status"], "process-complete")
            self.assertEqual(resumed["entries"]["visual"]["attempts"], 1)
            self.assertEqual(resumed["entries"]["synaxis-ground"]["attempts"], 2)
            self.assertEqual(resumed["entries"]["evidence"]["attempts"], 2)
            self.assertEqual((run / "candidate-index.json").read_text(), "complete")

    def test_non_quality_failure_stops_dependent_stages(self):
        for stage, status, next_stage in (("synaxis-ground", 1, "visual"),
                                          ("visual", 42, "review_packet")):
            with self.subTest(stage=stage), tempfile.TemporaryDirectory() as tmp:
                nas = Path(tmp)
                run = nas / "Visual/ProductionRuns/recovery"
                self.assertEqual(self.dispatch_fixture(nas, {stage: status}), status)
                report = production.status(run)
                self.assertEqual(report["entries"][stage]["status"], "failed")
                self.assertEqual(report["entries"][next_stage]["status"], "pending")
                self.assertFalse((run / "candidate-index.json").exists())

    def test_safety_failure_takes_priority_over_lighting_rejection(self):
        with tempfile.TemporaryDirectory() as tmp:
            nas = Path(tmp)
            run = nas / "Visual/ProductionRuns/recovery"
            with self.assertRaisesRegex(RuntimeError, "GPU temperature"):
                self.dispatch_fixture(nas, {"synaxis-ground": 42}, unsafe_after="synaxis-ground")
            report = production.status(run)
            self.assertEqual(report["entries"]["synaxis-ground"]["status"], "failed")
            self.assertEqual(report["entries"]["visual"]["status"], "pending")

    @staticmethod
    def dispatch_fixture(nas, codes, source="source", unsafe_after=None):
        run = nas / "Visual/ProductionRuns/recovery"
        last_stage = None

        def invoke(argv, **kwargs):
            nonlocal last_stage
            command = argv[argv.index("--") + 1:] if "--" in argv else argv
            name = command[0]
            last_stage = name
            rc = codes.get(name, 0)
            if rc == 0 and name in production.LIGHTING_STAGES:
                folder = nas / "Visual/Lighting" / command[-1]
                folder.mkdir(parents=True)
                (folder / "validated-bake.json").write_text("{}")
            if "--output" in command:
                Path(command[-1]).write_text(name)
            if name == "evidence":
                state = json.loads((run / "production.json").read_text())
                deferred = any(e["status"] == "deferred" for e in state["entries"].values())
                (run / "candidate-index.json").write_text("partial" if deferred else "complete")
            return SimpleNamespace(returncode=rc)

        home = nas / "factory-home"
        home.mkdir(exist_ok=True)
        args = SimpleNamespace(batch="recovery", execute=True, status=False, check=False, until=None,
                               godot="godot.exe", linux_godot="/usr/local/bin/godot", visual_mode="full")
        with (
            patch.multiple(production, NAS=nas, HOME=home),
            patch.object(production, "build_plan", return_value={name: ([name], {}) for name in production.STAGES}),
            patch.object(production, "preflight", return_value="4.7.2"),
            patch.object(production, "git", side_effect=lambda *a: source if a[0] == "rev-parse" else ""),
            patch.object(production, "music_complete", return_value=True),
            patch.object(production, "snapshot", return_value={}),
            patch.object(production, "violation", side_effect=lambda *a, **k: "GPU temperature threshold reached"
                         if unsafe_after and last_stage == unsafe_after else None),
            patch.object(production.subprocess, "run", side_effect=invoke),
        ):
            return production.dispatch(args)


if __name__ == "__main__":
    unittest.main()
