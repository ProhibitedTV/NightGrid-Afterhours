#!/usr/bin/env python3
"""Fail-closed commercial asset ledger checker; does not certify legal rights."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

CATEGORIES = {"original", "third-party", "generated", "engine", "dependency"}

def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def windows_payload(root):
    """Inventory the real bundle and inner archive independently of the ledger."""
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
    from dlc_inventory.inventory import inventory as inspect_pck

    root = root.resolve(strict=True)
    pack = "NightGrid-Afterhours.pck"
    hashes = {}
    seen = set()
    for path in sorted(root.rglob("*")):
        name = path.relative_to(root).as_posix()
        if (path.is_symlink() or not path.resolve().is_relative_to(root)
                or name.split("/")[0].casefold() == "packed"
                or name.casefold() in seen):
            raise ValueError("Ambiguous or linked bundle entry: " + name)
        seen.add(name.casefold())
        if path.is_dir():
            continue
        if not path.is_file():
            raise ValueError("Unexpected special file: " + name)
        hashes[name] = digest(path)
    if not {pack, "NightGrid-Afterhours.exe", "BUILD-INFO.txt"} <= hashes.keys():
        raise ValueError("Expected unified Windows EXE, PCK and build identity")
    for name, entry in inspect_pck(root / pack).items():
        hashes["packed/" + name] = entry["sha256"]
    return hashes


def verify(root, inventory, ledger, *, payload=None):
    if not isinstance(inventory, dict) or inventory.get("schema") != 1:
        raise ValueError("Invalid inventory schema")
    if not isinstance(ledger, dict) or ledger.get("schema") != 1:
        raise ValueError("Invalid ledger schema")
    files = inventory.get("files")
    entries = ledger.get("entries")
    if not isinstance(files, list) or not files or not isinstance(entries, list):
        raise ValueError("Nonempty release inventory and ledger array required")
    if any(not isinstance(x, str) or not x for x in files) or len(set(files)) != len(files):
        raise ValueError("Invalid or duplicate inventory path")
    by_path = {}
    for entry in entries:
        if not isinstance(entry, dict) or not isinstance(entry.get("path"), str):
            raise ValueError("Invalid ledger entry")
        if entry["path"] in by_path:
            raise ValueError("Duplicate ledger entry")
        by_path[entry["path"]] = entry
    errors = []
    root = root.resolve()
    for name in sorted(files):
        rel = Path(name)
        if rel.is_absolute() or ".." in rel.parts or "\\" in name or rel.as_posix() != name or ":" in name:
            errors.append(name + ": unsafe path")
            continue
        if payload is None:
            path = (root / rel).resolve()
            if not path.is_relative_to(root) or not path.is_file():
                errors.append(name + ": missing or outside release root")
                continue
            sha = digest(path)
        else:
            sha = payload[name]
        entry = by_path.get(name)
        if entry is None:
            errors.append(name + ": missing clearance")
            continue
        if entry.get("sha256") != sha:
            errors.append(name + ": hash mismatch")
        if entry.get("status") != "commercial-approved" or entry.get("category") not in CATEGORIES:
            errors.append(name + ": not commercially approved")
        for key in ("source", "license", "evidence", "reviewer", "review_date"):
            if not isinstance(entry.get(key), str) or not entry[key].strip():
                errors.append(name + ": missing " + key)
        if entry.get("category") == "generated":
            for key in ("model", "checkpoint", "output_rights_evidence", "human_review"):
                if not isinstance(entry.get(key), str) or not entry[key].strip():
                    errors.append(name + ": missing " + key)
    return errors

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--root", type=Path, required=True)
    mode = p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--inventory", type=Path)
    mode.add_argument("--windows", action="store_true", help="Enumerate the delivered bundle and PCK")
    p.add_argument("--ledger", type=Path)
    p.add_argument("--write-inventory", type=Path, help="Write bundle evidence outside the delivered directory")
    a = p.parse_args()
    if not a.windows and (not a.ledger or a.write_inventory):
        p.error("Source inventory requires --ledger and cannot write a Windows report")
    if a.windows and not (a.ledger or a.write_inventory):
        p.error("Provide a ledger to check or an inventory output path")
    try:
        payload = windows_payload(a.root) if a.windows else None
        inv = ({"schema": 1, "files": sorted(payload), "sha256": payload} if a.windows
               else json.loads(a.inventory.read_text(encoding="utf-8")))
        if a.write_inventory:
            if a.write_inventory.resolve().is_relative_to(a.root.resolve()):
                raise ValueError("Write inventory outside the bundle")
            with a.write_inventory.open("x", encoding="utf-8") as out:
                json.dump(inv, out, indent=2, sort_keys=True)
            print(json.dumps({"status": "inventory-only", "files": len(payload),
                              "commercial_approval": False}))
            if not a.ledger:
                return 0
        errors = verify(a.root, inv, json.loads(a.ledger.read_text(encoding="utf-8")), payload=payload)
    except (OSError, ValueError, TypeError) as exc:
        errors = [str(exc)]
    print(json.dumps({"status": "blocked" if errors else "ledger-check-passed",
                      "scope": "bundle bytes and PCK entries" if a.windows else "supplied inventory only",
                      "errors": errors}, indent=2))
    return int(bool(errors))

if __name__ == "__main__":
    sys.exit(main())
