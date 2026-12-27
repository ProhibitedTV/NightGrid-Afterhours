"""Read-only inventory for standalone, unencrypted Godot 4.7.2 and 4.8.0 format-4 PCKs.

This is an audit, not a loader or release authorization. Format pinned to
Godot 4.7.2-stable core/io/file_access_pack.{h,cpp}, core/io/pck_packer.cpp
and editor/export/editor_export_platform.cpp. Never mounts or extracts.
"""
import argparse
from bisect import bisect_left
import hashlib
import json
from pathlib import Path
import re
import struct

HEADER = struct.Struct("<6I2Q")
ENTRY = struct.Struct("<QQ16sI")
MAX_ENTRIES = 100_000
MAX_PATH_BYTES = 1024
MAX_DIRECTORY_BYTES = 64 * 1024 * 1024
MAX_PACK_BYTES = 128 * 1024**3
MAGIC = 0x43504447
GENERATED_SHARED = frozenset(("project.binary", ".godot/uid_cache.bin",
                              ".godot/global_script_class_cache.cfg"))
PART = re.compile(r"[A-Za-z0-9_. -]+")
PACK_ID = re.compile(r"nightgrid\.[a-z][a-z0-9_]*(?:\.[a-z][a-z0-9_]*)+")
WINDOWS_DEVICE = re.compile(r"(?i:con|prn|aux|nul|com[0-9]|lpt[0-9])(?:\..*)?")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def read_exact(f, size):
    data = f.read(size)
    require(len(data) == size, "truncated PCK")
    return data


def canonical_path(raw):
    require(len(raw) % 4 == 0, "misaligned PCK path")
    trimmed = raw.rstrip(b"\0")
    require(0 <= len(raw) - len(trimmed) <= 3 and b"\0" not in trimmed,
            "invalid path padding")
    name = trimmed.decode("ascii")
    if name.startswith("res://"):
        name = name[6:]
    parts = name.split("/")
    require(all(p not in ("", ".", "..") and PART.fullmatch(p)
                and not p.startswith(" ") and not p.endswith((" ", "."))
                for p in parts), "unsafe or noncanonical PCK path")
    require(all(not WINDOWS_DEVICE.fullmatch(p) for p in parts), "reserved Windows path")
    return name


def digest_region(f, offset, size):
    md5 = hashlib.md5(usedforsecurity=False)
    sha = hashlib.sha256()
    f.seek(offset)
    remaining = size
    while remaining:
        data = read_exact(f, min(remaining, 1024 * 1024))
        md5.update(data)
        sha.update(data)
        remaining -= len(data)
    return md5.digest(), sha.hexdigest()


def inventory(path):
    path = Path(path)
    require(path.is_file() and not path.is_symlink(), "expected regular standalone PCK")
    with path.open("rb") as f:
        f.seek(0, 2)
        size = f.tell()
        require(108 <= size <= MAX_PACK_BYTES, "unsupported PCK size")
        f.seek(0)
        magic, fmt, major, minor, patch, flags, base, directory = HEADER.unpack(read_exact(f, HEADER.size))
        require((magic, fmt, major, minor, patch) in ((MAGIC, 4, 4, 7, 2), (MAGIC, 4, 4, 8, 0)),
                "unsupported PCK magic, format or engine revision")
        require(flags == 2, "encrypted, sparse or unsupported pack flags")
        require(104 <= base <= directory <= size-4, "invalid PCK offsets")
        require(size-directory <= MAX_DIRECTORY_BYTES, "PCK directory too large")
        f.seek(directory)
        count, = struct.unpack("<I", read_exact(f, 4))
        require(0 < count <= MAX_ENTRIES, "invalid PCK entry count")
        records = {}
        folded = set()
        for _ in range(count):
            length, = struct.unpack("<I", read_exact(f, 4))
            require(0 < length <= MAX_PATH_BYTES, "invalid PCK path length")
            name = canonical_path(read_exact(f, length))
            require(name.casefold() not in folded, "duplicate or case-aliased path: " + name)
            folded.add(name.casefold())
            offset, length, md5, entry_flags = ENTRY.unpack(read_exact(f, ENTRY.size))
            # Godot handles removals separately from p_replace_files. No delta,
            # removal or encrypted entries permitted in independent DLC.
            require(entry_flags == 0, "patch/removal/encrypted/unknown entry: " + name)
            require(base + offset <= directory and length <= directory - (base + offset),
                    "payload outside data area: " + name)
            records[name] = (base+offset, length, md5)
        require(f.tell() == size, "unexpected bytes after PCK directory")
        for name in folded:
            parts = name.split("/")
            require(not any("/".join(parts[:i]) in folded for i in range(1, len(parts))),
                    "file/directory path conflict: " + name)
        last = base
        for start, length, _ in sorted(records.values()):
            if length:
                require(start >= last, "overlapping PCK payloads")
                last = start + length
        result = {}
        for name, (offset, length, expected) in sorted(records.items()):
            actual, sha = digest_region(f, offset, length)
            require(actual == expected, "payload MD5 mismatch: " + name)
            result[name] = {"size": length, "sha256": sha}
        return result


def compare(base, optional, pack_id):
    require(isinstance(pack_id, str) and len(pack_id) <= 96 and PACK_ID.fullmatch(pack_id),
            "invalid pack ID")
    prefix = "dlc/" + pack_id + "/"
    base_index = {key.casefold(): key for key in base}
    base_keys = sorted(base_index)
    collisions, namespaced, external = [], [], []
    for key, info in sorted(optional.items()):
        other = base_index.get(key.casefold())
        if other is not None:
            collisions.append({"path": key, "base_path": other,
                               "same_bytes": info == base[other],
                               "known_generated_metadata": key == other and key in GENERATED_SHARED})
        else:
            folded = key.casefold()
            parts = folded.split("/")
            conflict = any("/".join(parts[:i]) in base_index for i in range(1, len(parts)))
            child = bisect_left(base_keys, folded + "/")
            conflict = conflict or (child < len(base_keys) and base_keys[child].startswith(folded + "/"))
            if conflict:
                collisions.append({"path": key, "base_path": None, "same_bytes": False,
                                   "known_generated_metadata": False, "directory_conflict": True})
            elif key.startswith(prefix):
                namespaced.append(key)
            else:
                external.append(key)
    return {"base_entries": len(base), "optional_entries": len(optional),
            "collisions": collisions, "namespaced": namespaced,
            "outside_namespace": external, "release_approved": False,
            "note": "Inventory only: generated metadata, import remaps, resource types and UID ownership require separate review."}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", required=True, type=Path)
    parser.add_argument("--optional", required=True, type=Path)
    parser.add_argument("--pack-id", required=True)
    args = parser.parse_args()
    report = compare(inventory(args.base), inventory(args.optional), args.pack_id)
    print(json.dumps(report, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
