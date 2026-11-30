"""Synthetic contract fixtures only; these do not constitute native evidence."""
import hashlib
import json
import struct
import tempfile
import unittest
from pathlib import Path
from check_opening_capture import NAMES, TIMES, ROUTE, verify

REV = "a"*40

class OpeningEvidence(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path = Path(self.temp.name)
        self.data = dict(source_revision=REV, renderer="forward_plus", driver="vulkan",
                         adapter="NVIDIA RTX 3060", resolution=[1920,1080],
                         mode="storyboard-not-performance", timeline_step_seconds=1/30,
                         hour=17, shots=[])
        for i, name in enumerate(NAMES):
            raw = b"\x89PNG\r\n\x1a\n" + struct.pack(">I",13) + b"IHDR" + struct.pack(">II",1920,1080) + bytes([i])*20
            (self.path/name).write_bytes(raw)
            self.data["shots"].append(dict(file=name, width=1920, height=1080,
                sha256=hashlib.sha256(raw).hexdigest(), bytes=len(raw), timeline_seconds=TIMES[i],
                actor_local=list(ROUTE[i]), camera_local=[0,1,2], camera_fov=76 if i==2 else 60,
                gate_open=i==2, arrival_active=i<9, input_blocked=i<9,
                gate_fraction=float(i==2), walk_speed_mps=0 if i in (1,8,9) else 1.2))

    def run_verify(self, integrated=True):
        (self.path/"capture.json").write_text(json.dumps(self.data))
        return verify(self.path,REV,integrated)

    def test_valid_contract(self):
        self.assertEqual(self.run_verify(),10)

    def test_changed_file(self):
        with (self.path/NAMES[2]).open("ab") as stream:
            stream.write(b"tampered")
        with self.assertRaisesRegex(ValueError,"altered"):
            self.run_verify()

    def test_wrong_revision(self):
        self.data["source_revision"] = "b"*40
        with self.assertRaisesRegex(ValueError,"Revision"):
            self.run_verify()

    def test_gate_desynchronized(self):
        self.data["shots"][2]["gate_fraction"] = .5
        with self.assertRaisesRegex(ValueError,"gate presentation"):
            self.run_verify()

    def test_handoff_blocked(self):
        self.data["shots"][-1]["input_blocked"] = True
        with self.assertRaisesRegex(ValueError,"input/cinematic"):
            self.run_verify()

    def test_legacy_capture(self):
        for shot in self.data["shots"]:
            del shot["gate_fraction"], shot["walk_speed_mps"]
        self.assertEqual(self.run_verify(False),10)
        with self.assertRaisesRegex(ValueError,"gate presentation"):
            self.run_verify()

if __name__ == "__main__":
    unittest.main()
