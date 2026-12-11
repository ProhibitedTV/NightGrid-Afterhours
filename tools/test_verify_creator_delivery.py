import json
import tempfile
import unittest
from pathlib import Path
from verify_creator_delivery import (CAST, REQUIRED, REQUIRED_CHECKS, PRIVATE_CHECKS,
                                     PRIVATE_DISTRIBUTION, ACTORS, PACKAGE, BANK_SOURCE_REVISION,
                                     expected_bank, sha256, verify)

REV = "a" * 40

class DeliveryTests(unittest.TestCase):
    def fixture(self, path):
        for name in REQUIRED:
            (path / name).write_bytes(b"synthetic payload")
        (path / "BUILD-INFO.txt").write_text("Source commit: " + REV + "\nChannel: development\n")
        (path / "CREATOR-MANIFEST.json").write_text(json.dumps({
            "revision": REV, "godot": "4.8.stable.official.6b1d9928d", "channel": "development",
            "candidate_hashes": CAST, "checks": sorted(REQUIRED_CHECKS),
        }))
        self.checksums(path)

    def checksums(self, path):
        (path / "SHA256SUMS.txt").write_text("".join(
            f"{sha256(path / name)}  {name}\n" for name in sorted(REQUIRED)))

    def test_delivery_and_corruption(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d)
            self.fixture(path)
            self.assertEqual(verify(path, REV)["native_acceptance"], "not verified")
            (path / "NightGrid-Afterhours.pck").write_bytes(b"corrupted")
            with self.assertRaises(ValueError):
                verify(path, REV)

    def test_mismatched_identity_even_with_matching_checksums(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d)
            self.fixture(path)
            with self.assertRaises(ValueError):
                verify(path, "b" * 40)
            manifest = path / "CREATOR-MANIFEST.json"
            data = json.loads(manifest.read_text())
            data["candidate_hashes"] = {}
            manifest.write_text(json.dumps(data))
            self.checksums(path)
            with self.assertRaises(ValueError):
                verify(path, REV)

    def test_private_bank_matches_independent_manifest(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            path = root / "delivery"
            path.mkdir()
            self.fixture(path)
            source = root / "bank.json"
            source.write_text(json.dumps({"schema": 1, "package": PACKAGE,
                "source_revision": BANK_SOURCE_REVISION,
                "actors": {actor: {"sha256": f"{i+1:064x}"}
                           for i, actor in enumerate(ACTORS)}}))
            bank = expected_bank(source)
            with self.assertRaises(ValueError):
                verify(path, REV, source)
            file = path / "CREATOR-MANIFEST.json"
            record = json.loads(file.read_text())
            record["private_character_bank"] = bank
            record["distribution"] = PRIVATE_DISTRIBUTION
            record["checks"] += sorted(PRIVATE_CHECKS)
            file.write_text(json.dumps(record))
            self.checksums(path)
            with self.assertRaises(ValueError):
                verify(path, REV)
            self.assertTrue(verify(path, REV, source)["private_bank_record_matches"])
            for key in ("manifest_sha256", "candidate_hashes"):
                bad = json.loads(json.dumps(record))
                bad["private_character_bank"][key] = "f" * 64
                file.write_text(json.dumps(bad))
                self.checksums(path)
                with self.assertRaises(ValueError):
                    verify(path, REV, source)
            file.write_text(json.dumps(record))
            self.checksums(path)
            source.write_text(source.read_text() + "\n")
            with self.assertRaises(ValueError):
                verify(path, REV, source)

    def test_duplicate_and_missing_manifest_entries(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d)
            self.fixture(path)
            sums = path / "SHA256SUMS.txt"
            lines = sums.read_text().splitlines()
            for content in [lines + [lines[0]], lines[1:], lines + ["a" * 64 + "  ../other"]]:
                sums.write_text("\n".join(content) + "\n")
                with self.assertRaises(ValueError):
                    verify(path, REV)

if __name__ == "__main__":
    unittest.main()
