import hashlib
import json
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch
from character_candidates import ACTORS, BATCHES, ANIMATIONS, inspect_glb, plan, profile, run, reuse_candidate


class CharacterCandidateTests(unittest.TestCase):
    def test_distinct_profiles_and_pinned_export(self):
        profiles = [json.loads(profile(actor))["params"] for actor in ACTORS]
        self.assertEqual(len({p["seed"] for p in profiles}), len(ACTORS))
        self.assertEqual({p["name"] for p in profiles}, set(ACTORS.values()))
        self.assertIn("ara3d@0.13.0", plan("dev_rao", Path("/candidate")))
        with tempfile.TemporaryDirectory() as root:
            out = Path(root)/"new"
            with patch("character_candidates.subprocess.run") as proc:
                run(out, list(ACTORS))
                proc.assert_not_called()
            self.assertFalse(out.exists())

    def test_standing_only(self):
        pair = BATCHES["standing"]
        self.assertEqual(pair, ("dev_rao", "rina_vale"))
        self.assertTrue(set(pair) < set(BATCHES["core"]))
        with tempfile.TemporaryDirectory() as root:
            out = Path(root) / "standing"
            with patch("character_candidates.subprocess.run") as proc, patch("builtins.print") as report:
                run(out, list(pair))
            proc.assert_not_called()
            self.assertFalse(out.exists())
            rows = [json.loads(args.args[0]) for args in report.call_args_list]
            self.assertEqual([row["actor"] for row in rows], list(pair))
            for row in rows:
                actor = row["actor"]
                self.assertEqual(row["profile_sha256"], hashlib.sha256(profile(actor)).hexdigest())
                self.assertTrue({"idle", "walk", "talk_gestures"} <= set(ANIMATIONS[actor]))

    def test_staff_batch_does_not_repeat_core_cast(self):
        core, remaining = BATCHES["core"], BATCHES["remaining-staff"]
        self.assertEqual(len(core), 4)
        self.assertEqual(len(remaining), 4)
        self.assertFalse(set(core) & set(remaining))
        street = BATCHES["street-pilot"]
        self.assertEqual(len(street), 16)
        self.assertFalse((set(core) | set(remaining)) & set(street))
        self.assertEqual(set(core) | set(remaining) | set(street), set(ACTORS))
        self.assertEqual(set(BATCHES["all"]), set(ACTORS))
        for actor in remaining:
            self.assertIn("talk_gestures", ANIMATIONS[actor])
            self.assertIn("--animations", plan(actor, Path("/candidate")))

    def test_unsigned_ara_modifier_rejects_negative_value(self):
        with tempfile.TemporaryDirectory() as root:
            folder = Path(root)
            data = json.loads(profile("rina_vale"))
            data["params"]["modifiers"]["head/head-rectangular"] = -0.07
            (folder / "rina_vale.json").write_text(json.dumps(data), encoding="utf-8")
            with patch("character_candidates.PROFILES", folder):
                with self.assertRaisesRegex(ValueError, "head/head-rectangular"):
                    profile("rina_vale")

    def test_structural_gate(self):
        # Synthetic JSON fixture, not a renderable model or proof of actual weights.
        attrs = {k: i for i, k in enumerate(
            ["POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0"])}
        doc = {"skins":[{"joints":list(range(1,56))}],
               "nodes":[{"skin":0,"mesh":0}]+[{} for _ in range(55)],
               "meshes":[{"primitives":[{"attributes":attrs}]}],
               "accessors":[{"count":3} for _ in attrs],
               "materials":[{"pbrMetallicRoughness":{"baseColorTexture":{}},
                             "normalTexture":{}}],
               "animations":[{"name":n,"channels":[{}]} for n in ("Idle","Walk")]}
        with tempfile.TemporaryDirectory() as root:
            path = Path(root)/"candidate.glb"
            def write():
                raw = json.dumps(doc).encode()
                raw += b" " * (-len(raw)%4)
                path.write_bytes(struct.pack("<4sIIII",b"glTF",2,len(raw)+20,len(raw),0x4E4F534A)+raw)
            write()
            self.assertEqual(inspect_glb(path)["weighted_primitives"],1)
            original = list(doc["animations"])
            doc["animations"].extend({"name": name, "channels": [{}]}
                                     for name in ("Talk with gestures", "Sit idle (chair)"))
            write()
            self.assertEqual(inspect_glb(path, ("idle", "walk", "talk_gestures",
                                                "sit_idle"))["weighted_primitives"], 1)
            doc["animations"] = original
            doc["animations"].pop()
            write()
            with self.assertRaisesRegex(ValueError,"Missing weighted"):
                inspect_glb(path)
            doc["images"] = [{"uri":"remote.png"}]
            write()
            with self.assertRaisesRegex(ValueError,"URI"):
                inspect_glb(path)

    def test_ambiguous_reuse_blocks_generation(self):
        actor = "dev_rao"
        with tempfile.TemporaryDirectory() as root:
            library = Path(root)
            for batch, raw in (("a", b"one"), ("b", b"two")):
                folder = library / batch / actor
                folder.mkdir(parents=True)
                (folder / "candidate.json").write_text("{}")
                (folder / "model.glb").write_bytes(raw)
            def verify(folder, actor, profile_bytes):
                model = folder / "model.glb"
                return {"structural": {"sha256": hashlib.sha256(model.read_bytes()).hexdigest()}}, model
            out = library / "new"
            with patch("character_candidates.verified_candidate", side_effect=verify), patch("character_candidates.subprocess.run") as proc:
                with self.assertRaisesRegex(ValueError, "review and select an existing hash"):
                    run(out, [actor], execute=True, reuse=True)
                proc.assert_not_called()
            self.assertFalse((out / actor).exists())
            self.assertEqual((library / "a" / actor / "model.glb").read_bytes(), b"one")
            self.assertEqual((library / "b" / actor / "model.glb").read_bytes(), b"two")

    def test_no_existing_candidate_allows_normal_export(self):
        with tempfile.TemporaryDirectory() as root:
            out = Path(root) / "new"
            out.mkdir()
            self.assertFalse(reuse_candidate(out, "dev_rao", profile("dev_rao")))
