import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
import sys
from resource_guard import violation, supervise, GIB


def fixture():
    return {"disks":{"windows_ssd":{"status":"available","free_bytes":30*GIB},
                     "nas":{"status":"available","free_bytes":100*GIB}},
            "gpu":[{"temperature_c":60}]}


class ResourceTests(unittest.TestCase):
    def test_limits(self):
        data=fixture()
        self.assertIsNone(violation(data,25,10,85))
        data["gpu"][0]["temperature_c"]=85
        self.assertIn("temperature",violation(data,25,10,85))
        data["disks"]["nas"]["status"]="not-mounted"
        self.assertIn("nas",violation(data,25,10,85))

    def test_fractional_temperature_threshold(self):
        data=fixture()
        data["gpu"][0]["temperature_c"]=84.99
        self.assertIsNone(violation(data,25,10,85))
        data["gpu"][0]["temperature_c"]=85.01
        self.assertIn("temperature",violation(data,25,10,85))

    def test_preflight_refuses_launch(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            data=fixture()
            data["disks"]["windows_ssd"]["free_bytes"]=1
            marker=root/"marker"
            with patch("resource_guard.snapshot",return_value=data):
                rc=supervise([sys.executable,"-c","from pathlib import Path; Path("+repr(str(marker))+").touch()"],root/"guard.jsonl",interval=5)
            self.assertEqual(rc,75)
            self.assertFalse(marker.exists())

    def test_successful_child(self):
        with tempfile.TemporaryDirectory() as tmp:
            with patch("resource_guard.snapshot",return_value=fixture()):
                self.assertEqual(supervise([sys.executable,"-c","pass"],Path(tmp)/"guard.jsonl",interval=5),0)

    def test_unique_attempt_logs_preserve_prior_telemetry(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            prior=root/"guard.jsonl"
            prior.write_text("previous attempt\n")
            with patch("resource_guard.snapshot",return_value=fixture()):
                for _ in range(2):
                    self.assertEqual(supervise([sys.executable,"-c","pass"],
                        prior,interval=5,unique_log=True),0)
            self.assertEqual(prior.read_text(),"previous attempt\n")
            logs=list(root.glob("guard-*.jsonl"))
            self.assertEqual(len(logs),2)
            import json
            for log in logs:
                record=json.loads(log.read_text().splitlines()[0])
                self.assertIsNone(record["stop_reason"])
                self.assertEqual(record["hardware"],fixture())

    def test_default_existing_log_fails_closed(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            prior=root/"guard.jsonl"
            prior.write_text("previous attempt")
            with patch("resource_guard.subprocess.Popen") as launch:
                with self.assertRaises(FileExistsError):
                    supervise([sys.executable,"-c","pass"],prior,interval=5)
                launch.assert_not_called()
            self.assertEqual(prior.read_text(),"previous attempt")

    def test_unique_log_does_not_weaken_preflight(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            data=fixture()
            data["gpu"][0]["temperature_c"]=90
            with patch("resource_guard.snapshot",return_value=data), patch("resource_guard.subprocess.Popen") as launch:
                self.assertEqual(supervise([sys.executable,"-c","pass"],root/"guard.jsonl",
                    interval=5,unique_log=True,require_gpu=True),75)
                launch.assert_not_called()
            self.assertEqual(len(list(root.glob("guard-*.jsonl"))),1)
