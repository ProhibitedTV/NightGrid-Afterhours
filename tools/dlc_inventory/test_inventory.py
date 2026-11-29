import hashlib
from pathlib import Path
import struct
import tempfile
import unittest

from inventory import compare, inventory, MAGIC


def make_pack(path, rows, flags=2, version=4):
    # Test writer, not a production export implementation.
    payload, table = bytearray(), bytearray()
    for name, data, entry_flags in rows:
        raw = name.encode("ascii")
        raw += b"\0" * ((-len(raw)) % 4)
        table += struct.pack("<I", len(raw)) + raw
        table += struct.pack("<QQ16sI", len(payload), len(data),
                             hashlib.md5(data, usedforsecurity=False).digest(), entry_flags)
        payload += data
    path.write_bytes(struct.pack("<6I2Q", MAGIC, version, 4, 7, 2, flags, 104,
                                 104+len(payload)) + b"\0"*64 + payload
                     + struct.pack("<I", len(rows)) + table)


class InventoryTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.path = Path(self.tmp.name)/"pack.pck"

    def test_inventory_and_hash(self):
        make_pack(self.path, [("res://dlc/nightgrid.fixture.side_job/a.tscn", b"abc", 0),
                              (".godot/uid_cache.bin", b"", 0)])
        rows = inventory(self.path)
        self.assertEqual(rows["dlc/nightgrid.fixture.side_job/a.tscn"],
                         {"size": 3, "sha256": hashlib.sha256(b"abc").hexdigest()})
        self.assertEqual(len(rows), 2)

    def test_unsafe_names_and_flags(self):
        for name in ("../x", "res://a/../x", "/absolute", "a//b", "a\\b", "a/CON.txt",
                     "a/end.", "a/end ", "a/\0x"):
            with self.subTest(name=name), self.assertRaises(ValueError):
                make_pack(self.path, [(name, b"x", 0)])
                inventory(self.path)
        for flag in (1, 2, 4, 8):
            with self.subTest(flag=flag), self.assertRaises(ValueError):
                make_pack(self.path, [("x", b"x", flag)])
                inventory(self.path)
        for flags in (0, 3, 6):
            with self.assertRaises(ValueError):
                make_pack(self.path, [("x", b"x", 0)], flags=flags)
                inventory(self.path)

    def test_aliases_and_directory_conflicts(self):
        for rows in [[("a", b"x", 0), ("res://A", b"y", 0)],
                     [("a", b"x", 0), ("a/b", b"y", 0)]]:
            with self.assertRaises(ValueError):
                make_pack(self.path, rows)
                inventory(self.path)

    def test_corrupt_and_truncated(self):
        make_pack(self.path, [("x", b"hello", 0)])
        original = self.path.read_bytes()
        for raw in (original[:-1], original+b"x", original[:104]+b"J"+original[105:],
                    original[:32]+struct.pack("<Q", 999999)+original[40:]):
            with self.assertRaises(ValueError):
                self.path.write_bytes(raw)
                inventory(self.path)

    def test_compare_never_approves_metadata(self):
        a = {"size": 1, "sha256": "a"*64}
        b = {"size": 1, "sha256": "b"*64}
        report = compare({"project.binary": a, "base/x": a, "ROOT": a},
                         {"project.binary": a, "base/X": b, "root/sub": b,
                          "dlc/nightgrid.fixture.side_job/room.tscn": a,
                          ".godot/imported/fixture.ctex": b},
                         "nightgrid.fixture.side_job")
        self.assertEqual(len(report["collisions"]), 3)
        self.assertEqual(report["outside_namespace"], [".godot/imported/fixture.ctex"])
        self.assertEqual(len(report["namespaced"]), 1)
        self.assertFalse(report["release_approved"])
        self.assertTrue(next(x for x in report["collisions"] if x["path"] == "project.binary")["same_bytes"])
        self.assertTrue(next(x for x in report["collisions"] if x["path"] == "project.binary")["known_generated_metadata"])


if __name__ == "__main__":
    unittest.main()
