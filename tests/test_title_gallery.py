import hashlib
import json
from pathlib import Path
import struct
import subprocess
import shutil
import sys
import tempfile
import unittest
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import check_title_gallery as gallery
import publish_title_gallery as publisher


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


class TitleGalleryTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.sha = "a" * 40
        self.record = dict(source_revision=self.sha, renderer="forward_plus",
                           driver="vulkan", volumetric_fog=True, engine="4.8-stable (official)",
                           adapter="NVIDIA GeForce RTX 3060", capture_only_low_radiance=False,
                           shots=[])
        for index, (name, (hour, phase)) in enumerate(gallery.EXPECTED.items()):
            # Synthetic verifier fixture only; never used as published game art.
            import random
            rng = random.Random(index)
            pixels = b"".join(b"\x00" + rng.randbytes(1920) for _ in range(1080))
            raw = (bytes.fromhex("89504e470d0a1a0a") +
                   chunk(b"IHDR", struct.pack(">IIBBBBB", 1920, 1080, 8, 0, 0, 0, 0)) +
                   chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b""))
            (self.root / name).write_bytes(raw)
            self.record["shots"].append(dict(file=name, hour=hour, fault_phase=phase,
                                             width=1920, height=1080, bytes=len(raw),
                                             sha256=hashlib.sha256(raw).hexdigest()))
        self.save()

    def save(self):
        (self.root / "capture.json").write_text(json.dumps(self.record), encoding="utf-8")

    def test_readme_hero_promotion(self):
        original = ("# NIGHTGRID: AFTERHOURS\n\nPitch\n\n" + publisher.START +
                    "\nold alley\n" + publisher.END + "\n\n## Life in Morrow Bay\n")
        updated = publisher.readme_with_hero(original, self.sha)
        self.assertTrue(updated.startswith("# NIGHTGRID: AFTERHOURS\n\n" + publisher.START))
        self.assertIn("docs/screenshots/title/01-title-night.png", updated)
        self.assertIn("Pitch", updated)
        self.assertIn("## Life in Morrow Bay", updated)
        self.assertNotIn("old alley", updated)
        self.assertEqual(updated, publisher.readme_with_hero(updated, self.sha))
        with self.assertRaisesRegex(ValueError, "one README hero block"):
            publisher.readme_with_hero("# NIGHTGRID: AFTERHOURS", self.sha)

    def test_publish_native_gallery_and_reject_changed_source(self):
        repo = self.root / "repo"
        repo.mkdir()
        def git(*args):
            return subprocess.check_output(["git", "-C", str(repo), *args], text=True).strip()
        git("init")
        git("config", "user.name", "Title test")
        git("config", "user.email", "title-test@example.invalid")
        readme = repo / "README.md"
        readme.write_text("# NIGHTGRID: AFTERHOURS\n\nPitch\n\n" +
                          publisher.START + "\nold alley\n" + publisher.END + "\n",
                          encoding="utf-8")
        project = repo / "project.godot"
        project.write_text("original", encoding="utf-8")
        git("add", "README.md", "project.godot")
        git("commit", "-m", "fixture")
        revision = git("rev-parse", "HEAD")
        self.record["source_revision"] = revision
        self.save()
        self.assertEqual(publisher.check_published(repo), "Native title hero pending")
        with self.assertRaisesRegex(ValueError, "native gallery is missing"):
            publisher.check_published(repo, True)
        result = publisher.publish(repo, self.root, revision)
        self.assertEqual(result["images"], 4)
        self.assertEqual(publisher.check_published(repo, True), "Published native title gallery verified")
        destination = repo / publisher.GALLERY
        for name in [*gallery.EXPECTED, "capture.json"]:
            self.assertEqual((destination / name).read_bytes(), (self.root / name).read_bytes())
        self.assertTrue(readme.read_text(encoding="utf-8").startswith(
            "# NIGHTGRID: AFTERHOURS\n\n" + publisher.START))
        with self.assertRaisesRegex(ValueError, "uncommitted changes"):
            publisher.publish(repo, self.root, revision)
        git("add", "README.md", str(publisher.GALLERY))
        git("commit", "-m", "publish")
        publisher.publish(repo, self.root, revision)
        self.assertEqual(git("status", "--porcelain"), "")
        original = readme.read_text(encoding="utf-8")
        readme.write_text(original.replace("1920×1080", "software render"), encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "retain the verified native hero"):
            publisher.check_published(repo, True)
        readme.write_text(original, encoding="utf-8")
        project.write_text("different", encoding="utf-8")
        git("add", "project.godot")
        git("commit", "-m", "changed source")
        with self.assertRaisesRegex(ValueError, "Game source changed"):
            publisher.publish(repo, self.root, revision)

    def test_generated_radio_does_not_mask_dirty_game_source(self):
        repo = self.root / "radio-repo"
        repo.mkdir()
        def git(*args):
            return subprocess.check_output(["git", "-C", str(repo), *args], text=True).strip()
        git("init")
        git("config", "user.name", "Title test")
        git("config", "user.email", "title-test@example.invalid")
        project = repo / "project.godot"
        project.write_text("original", encoding="utf-8")
        git("add", "project.godot")
        git("commit", "-m", "fixture")
        radio = repo / "assets/audio/mbpd"
        radio.mkdir(parents=True)
        for relative in publisher.GENERATED_RADIO:
            (repo / relative).write_bytes(b"generated fixture")
        publisher.require_clean_game(repo)
        rogue = radio / "unknown.wav"
        rogue.write_bytes(b"untracked source")
        with self.assertRaisesRegex(ValueError, "unexpected untracked"):
            publisher.require_clean_game(repo)
        rogue.unlink()
        tracked = radio / "report.wav"
        git("add", str(tracked))
        with self.assertRaisesRegex(ValueError, "uncommitted tracked"):
            publisher.require_clean_game(repo)
        git("commit", "-m", "track fixture")
        tracked.write_bytes(b"changed tracked file")
        with self.assertRaisesRegex(ValueError, "uncommitted tracked"):
            publisher.require_clean_game(repo)
        git("restore", str(tracked))
        project.write_text("modified", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "uncommitted tracked"):
            publisher.require_clean_game(repo)

    def test_native_and_wrong_revision(self):
        self.assertEqual(gallery.verify(self.root, self.sha, True)["images"], 4)
        with self.assertRaisesRegex(ValueError, "revision mismatch"):
            gallery.verify(self.root, "b" * 40)

    def test_archived_stable_and_reject_preview(self):
        self.record["engine"] = "4.7.2-stable (official)"
        self.save()
        self.assertEqual(gallery.verify(self.root, self.sha)["images"], 4)
        self.record["engine"] = "4.8-rc3 (official)"
        self.save()
        with self.assertRaisesRegex(ValueError, "Unexpected engine version"):
            gallery.verify(self.root, self.sha)

    def test_reduced_radiance_and_state_mismatch(self):
        self.record["capture_only_low_radiance"] = True
        self.save()
        with self.assertRaisesRegex(ValueError, "full sky radiance"):
            gallery.verify(self.root, self.sha, True)
        self.record["shots"][0]["hour"] = 12
        self.save()
        with self.assertRaisesRegex(ValueError, "Wrong shot state"):
            gallery.verify(self.root, self.sha)

    def test_changed_image(self):
        path = self.root / self.record["shots"][0]["file"]
        raw = bytearray(path.read_bytes())
        raw[100] ^= 1
        path.write_bytes(raw)
        with self.assertRaisesRegex(ValueError, "changed PNG"):
            gallery.verify(self.root, self.sha)

    def test_software_assembly_rejects_mixed_revision(self):
        parts = self.root / "parts"
        parts.mkdir()
        for shot in self.record["shots"]:
            name = shot["file"]
            part = parts / name
            part.mkdir()
            shutil.copyfile(self.root / name, part / name)
            record = dict(self.record, capture_only_low_radiance=True, shots=[shot])
            (part / "capture.json").write_text(json.dumps(record), encoding="utf-8")
        # Native fixture is 1920x1080; software CI insists on 1280x720.
        with self.assertRaisesRegex(ValueError, "Unexpected CI capture resolution"):
            gallery.assemble(parts, self.root / "wrong-resolution", self.sha)
        part = parts / next(iter(gallery.EXPECTED)) / "capture.json"
        record = json.loads(part.read_text())
        record["source_revision"] = "b"*40
        part.write_text(json.dumps(record))
        with self.assertRaisesRegex(ValueError, "revision mismatch"):
            gallery.assemble(parts, self.root / "wrong-revision", self.sha)
        self.assertFalse((self.root / "wrong-revision").exists())


if __name__ == "__main__":
    unittest.main()
