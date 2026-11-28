"""Exercise wrapper forwarding with no Blender, mounts or NAS writes."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


class RefineWrapperTests(unittest.TestCase):
    def test_scoped_normal_exceptions(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "candidates").mkdir()
            for name, body in (
                ("mountpoint", "#!/bin/sh\nexit 0\n"),
                ("blender", "#!/usr/bin/env python3\nimport json,sys\nprint(json.dumps(sys.argv[1:]))\n"),
            ):
                file = root / name
                file.write_text(body)
                file.chmod(0o755)
            wrapper = Path(__file__).with_name("run_refine.sh")
            env = dict(os.environ, PATH=str(root)+os.pathsep+os.environ["PATH"],
                       ANUBIS_VISUAL_OUT=str(root), ANUBIS_REFINED_OUT=str(root/"out"),
                       ANUBIS_NORMAL_EXCEPTION_BATCH="visual-night2-horizon",
                       ANUBIS_NORMAL_EXCEPTION_CANDIDATES="night2-horizon.garden-raised-bed.v1 night2-horizon.garden-raised-bed.v2",
                       ANUBIS_REUSE_REFINEMENT_SCRIPT_SHA="", ANUBIS_QUARANTINE_BATCH="")
            def call(batch, **extra):
                return subprocess.run(["bash",str(wrapper),"--project-normals","--bake-ao"],
                    env=dict(env,ANUBIS_BATCH=batch,**extra),capture_output=True,text=True)
            match=call("visual-night2-horizon")
            self.assertEqual(match.returncode,0,match.stderr)
            args=json.loads(match.stdout)
            self.assertEqual(args.count("--omit-projected-normal"),2)
            self.assertEqual([args[i+1] for i,v in enumerate(args) if v=="--omit-projected-normal"],
                env["ANUBIS_NORMAL_EXCEPTION_CANDIDATES"].split())
            self.assertIn("--project-normals",args)
            self.assertIn("--bake-ao",args)
            other=call("visual-night2-north-quay")
            self.assertEqual(other.returncode,0,other.stderr)
            self.assertNotIn("--omit-projected-normal",json.loads(other.stdout))
            bad=call("visual-night2-horizon",ANUBIS_NORMAL_EXCEPTION_CANDIDATES="../escape")
            self.assertEqual(bad.returncode,2)
            missing=call("visual-night2-horizon",ANUBIS_NORMAL_EXCEPTION_CANDIDATES="")
            self.assertEqual(missing.returncode,2)
