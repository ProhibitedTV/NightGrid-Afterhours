import json
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from batch_queue import plan,run,status


class QueueTests(unittest.TestCase):
    def test_resume_and_changed_plan(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            cat=root/"catalog.json"
            cat.write_text(json.dumps({"batch":"visual-002"}))
            manifest=root/"queue.json"
            data={"schema":1,"id":"fixture","batches":[{"batch":"visual-001"},
                  {"batch":"visual-002","catalog":"catalog.json"}]}
            manifest.write_text(json.dumps(data))
            calls=[]
            def fake(args,env):
                calls.append(env["ANUBIS_BATCH"])
                return SimpleNamespace(returncode=1 if len(calls)==2 else 0)
            self.assertEqual(run(manifest,root/"runs",root/"launcher",fake),1)
            self.assertEqual(run(manifest,root/"runs",root/"launcher",fake),0)
            self.assertEqual(calls,["visual-001","visual-002","visual-002"])
            cat.write_text(json.dumps({"batch":"visual-002","changed":True}))
            with self.assertRaises(ValueError):
                run(manifest,root/"runs",root/"launcher",fake)

    def test_reject_duplicate(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/"queue.json"
            p.write_text(json.dumps({"schema":1,"id":"fixture","batches":[{"batch":"visual-001"}]*2}))
            with self.assertRaises(ValueError):
                plan(p)

    def test_read_only_status_during_dispatch(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            manifest=root/"queue.json"
            manifest.write_text(json.dumps({"schema":1,"id":"fixture","batches":[{"batch":"visual-001"}]}))
            ledger=root/"FactoryQueues"
            self.assertEqual(status(manifest,ledger)["status"],"not-started")
            self.assertFalse(ledger.exists())
            def fake(args,env):
                before=(ledger/"fixture.json").read_bytes()
                snapshot=status(manifest,ledger)
                self.assertEqual(snapshot["status"],"running")
                self.assertEqual(snapshot["entries"][0]["attempts"],1)
                batch_root=root/"FactoryRuns"
                ident="20261128T215259Z-4c9d17e89b59"
                candidate=batch_root/ident
                candidate.mkdir(parents=True)
                (batch_root/"latest.json").write_text(json.dumps({"id":ident}))
                factory={"id":ident,"mode":"full","status":"running","started":"2000-01-01T00:00:00+00:00",
                         "stages":{"generation":{"status":"running"}}}
                (candidate/"run.json").write_text(json.dumps(factory))
                self.assertNotIn("stages",status(manifest,ledger)["entries"][0])
                factory["started"]=snapshot["entries"][0]["started"]
                (candidate/"run.json").write_text(json.dumps(factory))
                self.assertEqual(status(manifest,ledger)["entries"][0]["stages"],{"generation":"running"})
                self.assertEqual((ledger/"fixture.json").read_bytes(),before)
                return SimpleNamespace(returncode=0)
            self.assertEqual(run(manifest,ledger,root/"launcher",fake),0)
            self.assertEqual(status(manifest,ledger)["completed"],1)
            data=json.loads(manifest.read_text())
            data["batches"][0]["mode"]="smoke"
            manifest.write_text(json.dumps(data))
            with self.assertRaises(ValueError):
                status(manifest,ledger)

    def test_retry_clears_terminal_fields_and_reads_legacy_snapshot(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            manifest=root/"queue.json"
            manifest.write_text(json.dumps({"schema":1,"id":"fixture","batches":[{"batch":"visual-001"}]}))
            ledger=root/"FactoryQueues"
            self.assertEqual(run(manifest,ledger,root/"launcher",lambda *a,**k: SimpleNamespace(returncode=7)),7)
            self.assertEqual(status(manifest,ledger)["entries"][0]["exit_code"],7)
            def retry(args,env):
                path=ledger/"fixture.json"
                state=json.loads(path.read_text())
                entry=state["entries"]["visual-001"]
                self.assertEqual(entry["attempts"],2)
                self.assertNotIn("finished",entry)
                self.assertNotIn("exit_code",entry)
                # Simulate an older dispatcher which retained terminal fields.
                entry.update(finished="2000-01-01T00:00:00+00:00",exit_code=7)
                path.write_text(json.dumps(state))
                before=path.read_bytes()
                item=status(manifest,ledger)["entries"][0]
                self.assertEqual(item["status"],"running")
                self.assertNotIn("finished",item)
                self.assertNotIn("exit_code",item)
                self.assertEqual(path.read_bytes(),before)
                return SimpleNamespace(returncode=0)
            self.assertEqual(run(manifest,ledger,root/"launcher",retry),0)
            self.assertEqual(status(manifest,ledger)["entries"][0]["exit_code"],0)

    def test_custom_batch_same_second_retry_ignores_previous_pointer(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            batch="visual-002"
            (root/"catalog.json").write_text(json.dumps({"batch":batch}))
            manifest=root/"queue.json"
            manifest.write_text(json.dumps({"schema":1,"id":"fixture","batches":[{"batch":batch,"catalog":"catalog.json"}]}))
            ledger=root/"FactoryQueues"
            runs=root/"FactoryRuns"/batch
            old="20261128T215259Z-4c9d17e89b59"
            new="20261128T215259Z-4c9d17e89b60"
            (runs/old).mkdir(parents=True)
            (runs/"latest.json").write_text(json.dumps({"id":old}))
            def fake(args,env):
                state=json.loads((ledger/"fixture.json").read_text())
                entry=state["entries"][batch]
                self.assertEqual(entry["previous_factory_run"],old)
                factory={"id":old,"mode":"full","status":"failed","started":entry["started"],
                         "stages":{"generation":{"status":"failed"}}}
                (runs/old/"run.json").write_text(json.dumps(factory))
                self.assertNotIn("factory_run",status(manifest,ledger)["entries"][0])
                (runs/new).mkdir()
                factory.update(id=new,status="running",stages={"generation":{"status":"running"}})
                (runs/new/"run.json").write_text(json.dumps(factory))
                (runs/"latest.json").write_text(json.dumps({"id":new}))
                self.assertEqual(status(manifest,ledger)["entries"][0]["factory_run"],new)
                # A legacy dispatch ledger cannot safely attribute same-second runs.
                entry.pop("previous_factory_run")
                (ledger/"fixture.json").write_text(json.dumps(state))
                self.assertNotIn("factory_run",status(manifest,ledger)["entries"][0])
                return SimpleNamespace(returncode=0)
            self.assertEqual(run(manifest,ledger,root/"launcher",fake),0)
