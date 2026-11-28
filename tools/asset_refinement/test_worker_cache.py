import os
import subprocess
import tempfile
from unittest.mock import patch
from pathlib import Path
import unittest
from check_worker_cache import revision, check, worker_revision

class WorkerCacheTests(unittest.TestCase):
    def test_revision(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            p=root/"owner--model.revision"
            p.write_text("a"*40+"\n")
            self.assertEqual(revision(root,"owner/model"),"a"*40)
            p.write_text("main")
            with self.assertRaises(ValueError):revision(root,"owner/model")
    def test_missing_setup_is_not_installed(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            with self.assertRaises(ValueError):check(root)
            self.assertEqual(list(root.iterdir()),[])

    def test_worker_revision_ignores_game_git_environment(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            def make_repo(name):
                path = root / name
                path.mkdir()
                subprocess.run(["git", "init", "-q", str(path)], check=True)
                subprocess.run(["git", "-C", str(path), "-c", "user.name=Test",
                                "-c", "user.email=test@example.invalid", "commit",
                                "-q", "--allow-empty", "-m", name], check=True)
                return path
            game = make_repo("game")
            worker = make_repo("worker")
            expected = worker_revision(worker)
            with patch.dict(os.environ, {"GIT_DIR": str(game / ".git"),
                                         "GIT_WORK_TREE": str(game)}):
                self.assertEqual(worker_revision(worker), expected)
