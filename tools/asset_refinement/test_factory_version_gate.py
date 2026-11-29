"""Exercise the actual Bash factory version gate, not just parser syntax."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import unittest

@unittest.skipUnless(shutil.which("bash"), "Bash required")
class FactoryVersionGateTests(unittest.TestCase):
    def test_exact_version_boundary(self):
        factory=Path(__file__).with_name("run_factory.sh").read_text()
        lines=[line.strip() for line in factory.splitlines()
               if 'Godot 4.7.2 required' in line and '--version' in line]
        self.assertEqual(len(lines),1)
        with tempfile.TemporaryDirectory() as tmp:
            exe=Path(tmp)/"godot"
            exe.write_text('#!/bin/sh\nprintf "%s\\n" "$FAKE_GODOT_VERSION"\n')
            exe.chmod(0o700)
            for version, expected in (
                ("4.7.2",0),("4.7.2.stable.official",0),
                ("4.7.2-stable",0),("4.7.2+build",0),
                ("4.7.20",2),("4.7.3",2),("4.7.2x",2),
                ("4.6.2",2),("",2)):
                with self.subTest(version=version):
                    proc=subprocess.run(["bash","-c","set -euo pipefail\n"+lines[0]],
                        env=dict(os.environ,ANUBIS_GODOT=str(exe),FAKE_GODOT_VERSION=version),
                        capture_output=True,text=True,timeout=5)
                    self.assertEqual(proc.returncode,expected,proc.stderr+proc.stdout)
                    self.assertNotIn("Invalid range",proc.stderr)
