import hashlib
from pathlib import Path
import sys
import tempfile
import struct
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools/release"))
from check_commercial_clearance import verify, windows_payload
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools/dlc_inventory"))
from test_inventory import make_pack

class ClearanceTest(unittest.TestCase):
    def test_delivered_windows_payload(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            pack = root / "NightGrid-Afterhours.pck"
            make_pack(pack, [("res://tracks/test.wav", b"sound", 0)])
            with pack.open("r+b") as f:
                f.seek(12)
                f.write(struct.pack("<II", 8, 0))
            for name in ("NightGrid-Afterhours.exe", "BUILD-INFO.txt", "extra.txt"):
                (root / name).write_bytes(b"external")
            payload = windows_payload(root)
            self.assertEqual(len(payload), 5)
            self.assertEqual(payload["packed/tracks/test.wav"], hashlib.sha256(b"sound").hexdigest())
            self.assertIn("extra.txt", payload)
            errors = verify(root, {"schema": 1, "files": list(payload)},
                            {"schema": 1, "entries": []}, payload=payload)
            self.assertEqual(len(errors), 5)
            self.assertIn("packed/tracks/test.wav: missing clearance", errors)
            (root / "packed").mkdir()
            with self.assertRaises(ValueError):
                windows_payload(root)

    def test_fail_closed(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "asset.wav").write_bytes(b"original")
            inv = {"schema": 1, "files": ["asset.wav"]}
            item = {"path": "asset.wav", "sha256": hashlib.sha256(b"original").hexdigest(),
                    "status": "commercial-approved", "category": "original",
                    "source": "creator", "license": "owned", "evidence": "fixture",
                    "reviewer": "fixture", "review_date": "2026-11-27"}
            self.assertEqual(verify(root, inv, {"schema": 1, "entries": [item]}), [])
            for changes in ({"status": "pending"}, {"sha256": "bad"}, {"license": ""},
                            {"category": "generated"}):
                self.assertTrue(verify(root, inv, {"schema": 1, "entries": [dict(item, **changes)]}))
            self.assertTrue(verify(root, inv, {"schema": 1, "entries": []}))
            self.assertTrue(verify(root, {"schema": 1, "files": ["../asset.wav"]},
                                   {"schema": 1, "entries": [item]}))
            (root / "asset.wav").write_bytes(b"changed")
            self.assertTrue(verify(root, inv, {"schema": 1, "entries": [item]}))

if __name__ == "__main__":
    unittest.main()
