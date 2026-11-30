"""Read-only candidate reuse audit. Never stage, generate, or approve a model."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import struct

import character_candidates as cc

# Read the exact runtime pins, not a second independently editable hash table.
PIN_FILE = cc.ROOT / "scripts/synaxis_creator_cast.gd"
PIN_IDS = {"dev": "dev_rao", "rina": "rina_vale", "people_ops": "dana_mercer",
           "jetson_wang": "jetson_wang"}


def cinematic_pins():
    rows = re.findall(r'"(dev|rina|people_ops|jetson_wang)":\s*\["([^"]+\.glb)",\s*"([0-9a-f]{64})"\]', PIN_FILE.read_text(encoding="utf-8"))
    pins = {PIN_IDS[id]: (filename, digest) for id, filename, digest in rows}
    if len(rows) != 4 or set(pins) != set(cc.CORE_CAST):
        raise ValueError("Cinematic runtime pin inventory changed")
    return pins


def audit(library, pins=None):
    library = library.resolve(strict=True)
    if not library.is_dir():
        raise ValueError("Expected existing character library")
    pins = cinematic_pins() if pins is None else pins
    records = {actor: {} for actor in cc.ACTORS}
    rejected = []
    # Scope: direct batch directories / actor / candidate.json only.
    for batch in sorted(library.iterdir()):
        if batch.is_symlink() or not batch.is_dir():
            continue
        for actor in cc.ACTORS:
            folder = batch / actor
            if not (folder / "candidate.json").is_file():
                continue
            try:
                record, model = cc.verified_candidate(folder, actor, cc.profile(actor))
                digest = record["structural"]["sha256"]
                entry = records[actor].setdefault(digest, {"sha256": digest, "clips": record["structural"]["clips"], "paths": []})
                entry["paths"].append(model.relative_to(library).as_posix())
            except (OSError, ValueError, KeyError, TypeError, struct.error) as error:
                rejected.append({"actor": actor, "batch": batch.name, "reason": str(error)})
    # Legacy cinematic deliveries can use a different profile or file name.
    # Only the byte-identical runtime pin qualifies; still inspect its rig.
    for batch in [library] + sorted(p for p in library.iterdir() if p.is_dir() and not p.is_symlink()):
        for actor, (filename, digest) in pins.items():
            for name in (filename, filename + ".bin"):
                model = batch / name
                if not model.is_file() or model.is_symlink():
                    continue
                try:
                    if hashlib.sha256(model.read_bytes()).hexdigest() != digest:
                        continue
                    evidence = cc.inspect_glb(model, cc.ANIMATIONS[actor])
                    entry = records[actor].setdefault(digest, {"sha256": digest, "clips": evidence["clips"], "paths": []})
                    entry["paths"].append(model.relative_to(library).as_posix())
                except (OSError, ValueError, KeyError, TypeError, struct.error) as error:
                    rejected.append({"actor": actor, "batch": batch.name, "reason": str(error)})
    actors = {}
    for actor, candidates in records.items():
        choices = list(candidates.values())
        pin = pins.get(actor, ("", ""))[1]
        exact = [row for row in choices if row["sha256"] == pin]
        status = ("exact-cinematic-pin-found" if exact else
                  "multiple-distinct-candidates-review" if len(choices) > 1 else
                  "compatible-candidate-review" if choices else "missing-compatible-candidate")
        actors[actor] = {"status": status, "required_clips": list(cc.ANIMATIONS[actor]),
                         "cinematic_pin": pin or None, "candidates": choices}
    return {"schema": 1, "scope": "direct batches and flat cinematic deliveries",
            "promotion_approved": False, "actors": actors, "rejected": rejected}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--library", required=True, type=Path)
    args = parser.parse_args()
    print(json.dumps(audit(args.library), indent=2, sort_keys=True))
