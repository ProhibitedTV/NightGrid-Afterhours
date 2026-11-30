import tempfile
from pathlib import Path
import unittest
from unittest.mock import patch
import hashlib
import audit_character_reuse as audit


class ReuseAuditTests(unittest.TestCase):
    def test_runtime_pin_inventory(self):
        self.assertEqual(set(audit.cinematic_pins()), set(audit.cc.CORE_CAST))

    def test_empty_library_is_read_only(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            report = audit.audit(root)
            self.assertFalse(report["promotion_approved"])
            self.assertEqual(len(report["actors"]), 24)
            self.assertTrue(all(a["status"] == "missing-compatible-candidate" for a in report["actors"].values()))
            self.assertEqual(list(root.iterdir()), [])

    def test_distinct_hashes_and_exact_pin(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            actor = "dev_rao"
            exact = b"exact fixture"
            digest = hashlib.sha256(exact).hexdigest()
            for batch, payload in (("one", exact), ("two", b"other fixture"), ("three", exact)):
                folder = root / batch / actor
                folder.mkdir(parents=True)
                (folder / "candidate.json").write_text("{}")
                (folder / "candidate.glb").write_bytes(payload)
            def verified(folder, actor, profile):
                model = folder / "candidate.glb"
                return {"structural": {"sha256": hashlib.sha256(model.read_bytes()).hexdigest(), "clips": ["Idle", "Walk"]}}, model
            with patch.object(audit.cc, "verified_candidate", side_effect=verified):
                report = audit.audit(root, {actor: ("dev.glb", digest)})
                row = report["actors"][actor]
                self.assertEqual(row["status"], "exact-cinematic-pin-found")
                self.assertEqual(len(row["candidates"]), 2)
                self.assertEqual(len(next(r for r in row["candidates"] if r["sha256"] == digest)["paths"]), 2)
                row = audit.audit(root, {})["actors"][actor]
                self.assertEqual(row["status"], "multiple-distinct-candidates-review")
                self.assertFalse(report["promotion_approved"])
