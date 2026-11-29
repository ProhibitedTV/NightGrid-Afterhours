"""Exercise NAS recovery with stubbed commands; never touch a real mount."""
import os
from pathlib import Path
import subprocess
import unittest

HELPER = Path(__file__).with_name("anubis_nas.sh")

class NasRecovery(unittest.TestCase):
    def call(self, state, source="Z:", library="yes", fstab="yes", fallback="yes"):
        script = r'''
set -euo pipefail
source "$1"
mountpoint() { [[ "$STATE" == mounted ]]; }
findmnt() { printf '%s\n' "$SOURCE"; }
mkdir() { echo mkdir; }
timeout() {
    shift 3
    case "$1" in
      test) [[ "$LIBRARY" == yes ]];;
      mount)
        if [[ "$2" == /mnt/z ]]; then
          echo fstab >&2
          if [[ "$FSTAB" == yes ]]; then STATE=mounted; return 0; fi
          return 1
        fi
        echo drvfs >&2
        if [[ "$FALLBACK" == yes ]]; then STATE=mounted; return 0; fi
        return 1;;
      *) return 99;;
    esac
}
# Simulate WSL root for the mount path, without requiring privileged CI.
source_text=$(declare -f ensure_anubis_nas)
eval "${source_text//\$EUID/0}"
ensure_anubis_nas
'''
        return subprocess.run(["bash","-c",script,"_",str(HELPER)],
            env=dict(os.environ,STATE=state,SOURCE=source,LIBRARY=library,
                     FSTAB=fstab,FALLBACK=fallback),capture_output=True,text=True,timeout=5)

    def test_already_mounted(self):
        r=self.call("mounted")
        self.assertEqual(r.returncode,0,r.stderr)
        self.assertNotIn("mkdir",r.stdout)
        self.assertNotIn("drvfs",r.stderr)

    def test_fstab_recovery(self):
        r=self.call("missing")
        self.assertEqual(r.returncode,0,r.stderr)
        self.assertIn("mkdir",r.stdout)
        self.assertNotIn("drvfs",r.stderr)

    def test_fallback(self):
        r=self.call("missing",fstab="no")
        self.assertEqual(r.returncode,0,r.stderr)
        self.assertIn("drvfs",r.stderr)

    def test_failure_never_accepted(self):
        for kwargs in ({"state":"missing","fstab":"no","fallback":"no"},
                       {"state":"mounted","source":"C:"},
                       {"state":"mounted","library":"no"}):
            with self.subTest(kwargs=kwargs):
                r=self.call(**kwargs)
                self.assertEqual(r.returncode,2,r.stderr)

if __name__ == "__main__":
    unittest.main()
