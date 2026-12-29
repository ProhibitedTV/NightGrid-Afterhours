import hashlib
import json
import tempfile
import unittest
from pathlib import Path

from night1_review import SOURCE, STAGES, review


class NightOneReview(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.run_dir = Path(folder.name) / "cascadia-night1"
        self.run_dir.mkdir()
        entries = {}
        for i, name in enumerate(STAGES):
            if i <= 12:
                log = name + "-1.log"
                (self.run_dir / log).write_bytes(name.encode())
                entries[name] = dict(status="failed" if i == 12 else "completed",
                                     attempts=1, exit_code=int(i == 12), log=log)
            else:
                entries[name] = dict(status="pending", attempts=0)
        self.state = dict(schema=1, entries=entries, signature=dict(source=SOURCE,
                          visual_mode="full", stages=list(STAGES), linux_godot_path="godot"))
        self.ledger = self.run_dir / "production.json"

    def save(self):
        payload = json.dumps(self.state).encode()
        self.ledger.write_bytes(payload)
        return hashlib.sha256(payload).hexdigest()

    def test_immutable(self):
        digest = self.save()
        before = {f.name: f.read_bytes() for f in self.run_dir.iterdir()}
        report = review(self.run_dir, digest)
        self.assertEqual(report["status"], "partial")
        self.assertEqual(report["approval"], "review-required")
        self.assertEqual(len(report["logs"]), 13)
        self.assertEqual([c["stage"] for c in report["independent_catalogs"]], ["visual", "visual_detail"])
        self.assertEqual(before, {f.name: f.read_bytes() for f in self.run_dir.iterdir()})

    def test_changed_source(self):
        self.state["signature"]["source"] = "a" * 40
        self.assertRaisesRegex(ValueError, "source", review, self.run_dir, self.save())

    def test_changed_bytes(self):
        digest = self.save()
        self.ledger.write_bytes(self.ledger.read_bytes() + b" ")
        self.assertRaisesRegex(ValueError, "changed", review, self.run_dir, digest)

    def test_missing_and_escaping_log(self):
        (self.run_dir / "reception-1.log").unlink()
        self.assertRaisesRegex(ValueError, "Missing", review, self.run_dir, self.save())
        self.state["entries"]["reception"]["log"] = "../reception-1.log"
        self.assertRaisesRegex(ValueError, "Invalid", review, self.run_dir, self.save())

    def test_attempted_visual(self):
        self.state["entries"]["visual"]["attempts"] = 1
        self.assertRaisesRegex(ValueError, "attempted", review, self.run_dir, self.save())
