"""Synthetic evidence tests, not native render acceptance."""
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from compare_opening_capture import compare
from test_check_opening_capture import OpeningEvidence, REV


class OpeningComparison(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        fixture = OpeningEvidence()
        fixture.setUp()
        self.addCleanup(fixture.doCleanups)
        fixture.run_verify()
        self.old = self.root / "original frames"
        self.new = self.root / "new frames"
        shutil.copytree(fixture.path, self.old)
        shutil.copytree(fixture.path, self.new)
        self.metadata = json.loads((self.new / "capture.json").read_text())
        self.metadata["source_revision"] = "b" * 40
        self._save()
        self.output = self.root / "review.html"

    def _save(self):
        (self.new / "capture.json").write_text(json.dumps(self.metadata))

    def _compare(self):
        return compare(self.old, self.new, REV, "b"*40, self.output)

    def test_pairing_and_relative_links(self):
        self.assertEqual(self._compare(), 10)
        page = self.output.read_text(encoding="utf-8")
        self.assertEqual(page.count("<section>"), 10)
        self.assertIn("original%20frames/01-street-approach.png", page)
        self.assertIn("new%20frames/10-playable-handoff.png", page)
        self.assertIn("not a performance benchmark", page)
        with self.assertRaisesRegex(ValueError, "overwrite"):
            self._compare()

    def test_reject_time_mismatch(self):
        self.metadata["hour"] += 1
        self._save()
        with self.assertRaisesRegex(ValueError, "time of day"):
            self._compare()
        self.assertFalse(self.output.exists())

    def test_reject_changed_image(self):
        with (self.new / "01-street-approach.png").open("ab") as stream:
            stream.write(b"changed")
        with self.assertRaisesRegex(ValueError, "altered"):
            self._compare()
        self.assertFalse(self.output.exists())
