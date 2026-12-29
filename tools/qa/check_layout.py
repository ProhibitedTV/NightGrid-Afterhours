"""Offline cross-check of the runtime registry, Godot survey and Forge sources."""
import hashlib
import json
import re
import sys
from pathlib import Path

from check_city_survey import ATLAS, HERE, ROOT, TABLES, check, require, xyz

sys.path.insert(0, str(ROOT / "tools"))
from asset_forge.catalog import fingerprint, local

PLAN = ROOT / "scripts/world_plan.gd"
INDEX = HERE / "scene-sources.json"
ALLEY = "scenes/brickwater_service_alley.tscn"
SPINE = "assets/models/nightgrid/brickwater_alley/service_spine.glb"


def unique(pairs):
    data = {}
    for key, value in pairs:
        require(key not in data, f"Duplicate registry key {key}")
        data[key] = value
    return data


def read(path):
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique)


def constant(source, name):
    match = re.search(r"^const " + name + r" = (\{.*?^\}|[^\n]+)", source, re.M | re.S)
    require(match, "Missing constant " + name)
    return json.loads(match[1], object_pairs_hook=unique)


def layout_digest(doc):
    content = {k: doc[k] for k in (*TABLES, "layout", "revision")}
    return hashlib.sha256(json.dumps(content, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def inventory(doc):
    paths = {p["model"][6:] for p in doc["parcels"] if "model" in p}
    paths.update((ALLEY, SPINE))
    assets = {}
    for name in sorted(paths):
        path = local(name)
        record = fingerprint(name)
        if path.suffix == ".gltf":
            data = path.read_bytes().replace(b"\r\n", b"\n")
            record.update(bytes=len(data), sha256=hashlib.sha256(data).hexdigest())
        if path.suffix == ".tscn":
            rights = "project"
            evidence = "LICENSE.md"
            proof = (ROOT / evidence).read_bytes().replace(b"\r\n", b"\n")
            proof_hash = hashlib.sha256(proof).hexdigest()
        else:
            folder = path.parent.name
            evidence = (Path(name).parent / {"shop_row": "source.json",
                        "brickwater_alley": "SERVICE_SPINE.json"}.get(folder, "SOURCE.json")).as_posix()
            proof_hash = fingerprint(evidence)["sha256"]
            source = read(local(evidence))
            if name.startswith("assets/models/polyhaven/"):
                require(source["license"] == "CC0 1.0", name + " CC0 record")
                rights = "CC0 1.0"
            else:
                require(name.startswith("assets/models/nightgrid/") and
                        ("original" in json.dumps(source).lower() or source.get("author") == "NightGrid Afterhours"),
                        name + " missing provenance")
                rights = "project geometry"
        assets["res://" + name] = dict(sha256=record["sha256"], license=rights,
                                       evidence=evidence, evidence_sha256=proof_hash)
    return {"schema": 1, "block_scenes": {"-2,1": ["res://" + ALLEY, "res://" + SPINE]}, "assets": assets}


def validate(doc, source, index):
    check(doc)
    require(not re.search(r"\b(RandomNumberGenerator|rand\w*|seed)\s*(?:\.|\()", source),
            "Runtime layout randomization")
    require(constant(source, "WORLD_LAYOUT_VERSION") == doc["revision"] and
            constant(source, "LAYOUT_ID") == doc["layout"], "Registry version")
    codes = constant(source, "PARCEL_CODES")
    landmarks = constant(source, "LANDMARK_BLOCKS")
    blocks = {b["id"]: b for b in doc["blocks"]}
    require(set(codes) == set(blocks) and landmarks ==
            {k: b["landmark"] for k, b in blocks.items() if b["landmark"]}, "Registry coverage")
    core, outer = (constant(source, k) for k in ("LOT_PROFILES", "OUTER_PROFILES"))
    parcels = {p["id"]: p for p in doc["parcels"]}
    excluded = constant(source, "NO_WALK_IN")
    require(sorted(excluded) == sorted(k for k, row in parcels.items()
            if not row["access"] or row["access"][0] != "walk-in"), "Door address drift")
    require(len(parcels) - len(excluded) == 101 and constant(source, "HOME_DOOR") in parcels and
            parcels[constant(source, "REPAIR_DOOR")]["priority"] == "pilot", "Door count or owner")
    sidewalks = {key: (a, b) for key, a, b in doc["walk_candidates"]}
    directions = [(0, -1), (1, 0), (0, 1), (-1, 0)]
    for key, block in blocks.items():
        x, z = map(int, key.split(","))
        catalog = core if -3 <= x < 3 and -3 <= z < 3 else outer
        require(len(codes[key]) == 2 and all(c in catalog for c in codes[key]), key + " profile")
        for i, (dx, dz) in enumerate(directions):
            adjacent = blocks.get(f"{x+dx},{z+dz}")
            require(not adjacent or block["edges"][i] == adjacent["edges"][(i+2) % 4],
                    key + " neighbor mismatch")
            cx, _, cz = block["center"]
            for pos, offset in zip(sidewalks[f"{key}:{i}"], (-13, 13)):
                require(xyz(pos, (cx+19.3*dx-offset*dz, .3, cz+19.3*dz+offset*dx)),
                        key + " sidewalk connector")
        if key in landmarks:
            continue
        for slot, code in enumerate(codes[key]):
            row = parcels[f"{key}:{slot}"]
            profile = catalog[code]
            require(row["size"] == [profile[k] for k in ("width", "height", "depth")]
                    and row["finish"] == profile["material"], row["id"] + " profile mismatch")
    require(layout_digest(doc) == constant(source, "LAYOUT_DIGEST"), "Layout digest drift")
    require(index == inventory(doc), "Scene source, license or fingerprint mismatch")


if __name__ == "__main__":
    validate(read(ATLAS), PLAN.read_text(encoding="utf-8"), read(INDEX))
    print("Fixed registry and scene sources verified")
