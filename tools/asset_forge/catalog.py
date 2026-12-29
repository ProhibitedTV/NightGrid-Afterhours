"""Read-only Asset Forge catalog v1. No downloads or game imports."""
from __future__ import annotations

import hashlib
import json
import math
import re
from pathlib import Path, PurePosixPath
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
STAGES = ("candidate", "generated", "integrated", "native-approved")
ROOTS = ("tools/", "docs/", "assets/models/", "assets/pbr/", "scripts/", "scenes/")
TEXT = {".json", ".md", ".py", ".gd", ".gdshader", ".tscn"}
ID = re.compile(r"[a-z][a-z0-9_-]*(?:\.[a-z0-9_-]+)*")
SHA = re.compile("[0-9a-f]{64}")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def unique_fields(pairs):
    result = dict(pairs)
    require(len(result) == len(pairs), "Duplicate JSON key")
    return result


def read(path):
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_fields)


def local(name, root=ROOT):
    """Reject alternate separators, drive paths, device names, links and aliases."""
    require(isinstance(name, str) and name.startswith(ROOTS)
            and re.fullmatch(r"[A-Za-z0-9_./-]+", name), f"Unsafe path {name!r}")
    path = root
    for part in name.split("/"):
        require(part and not part.endswith(".") and not re.fullmatch(
            r"(?i:con|prn|aux|nul|com\d|lpt\d)(?:\..*)?", part), f"Unsafe path {name}")
        path = path / part
        require(not path.is_symlink() and path.resolve().is_relative_to(root.resolve()),
                f"Linked or escaping path {name}")
    require(path.is_file(), f"Missing file {name}")
    return path


def fingerprint(name, root=ROOT):
    file = local(name, root)
    data = file.read_bytes()
    if file.suffix in TEXT:
        data = data.replace(b"\r\n", b"\n")
    return {"path": name, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}


def positive(n):
    return type(n) is int and n > 0


def check_file(record, root):
    name = record["path"]
    require(positive(record["bytes"]) and SHA.fullmatch(record["sha256"])
            and record == fingerprint(name, root), f"Hash or size mismatch for {name}")
    return name


def check_source(source, files, root):
    url = urlsplit(source["origin"])
    require(url.scheme == "https" and url.hostname and not url.username and not url.password
            and not any(c.isspace() for c in source["origin"]), "Invalid origin URL")
    license_id = source["license"]
    require(license_id in ("CC0-1.0", "LicenseRef-NightGrid-Original"), "Unreviewed license")
    evidence = source["evidence"]
    require(evidence in files and source["files"] and set(source["files"]) <= files,
            "Unregistered provenance dependency")
    if license_id == "CC0-1.0":
        require(evidence == "assets/pbr/polyhaven/SOURCE.json", "Unregistered CC0 authority")
        data = read(local(evidence, root))["assets"][source["id"]]
        known = read(local("tools/urban_asset_catalog.json", root))["reuse"]
        require(any(x["id"] == data["asset"] for x in known)
                and data["license"] == "CC0 1.0" and data["page"] == source["origin"],
                "CC0 source mismatch")
        require(sorted(set(source["files"]) - {evidence}) == sorted(x["file"] for x in data["files"].values()),
                "Incomplete material source")
        for rec in data["files"].values():
            item = fingerprint(rec["file"], root)
            require((rec["sha256"], rec["bytes"]) == (item["sha256"], item["bytes"]),
                    "CC0 map differs from upstream record")
    else:
        require(source["origin"] == "https://github.com/ProhibitedTV/NightGrid-Afterhours/blob/main/" + evidence
                and "Original NightGrid" in local(evidence, root).read_text(encoding="utf-8"),
                "Missing first-party provenance")


def check_entry(entry, root, registered):
    name = entry["id"]
    require(ID.fullmatch(name) and entry["type"] in {"architecture", "prop", "vehicle", "character"},
            "Invalid family or id")
    require(positive(entry["build"]) and entry["status"] in STAGES, "Invalid build/status")
    files = {check_file(f, root) for f in entry["files"]}
    require(len(files) == len(entry["files"]), "Duplicate file registration")
    model = entry["model"]
    require(model in files and model.startswith("assets/models/")
            and PurePosixPath(model).suffix in (".glb", ".gltf") and entry["target"] == "res://" + model,
            "Missing model or incorrect Godot resource")
    require(model.casefold() not in registered, "Model already registered")
    registered.add(model.casefold())
    for key in ("inputs", "materials"):
        require(entry[key] and set(entry[key]) <= files, f"Unresolved {key}")
    geometry = entry["geometry"]
    require(geometry["units"] == "m" and geometry["up"] == "+Y"
            and geometry["forward"] in {"+Z", "-Z"} and len(geometry["pivot"]) == 3
            and all(type(v) in (int, float) and math.isfinite(v) for v in geometry["pivot"]),
            "Invalid metric pivot or axes")
    require(entry["collision"] in {"none", "host", "separate"} and entry["lod"] in
            {"godot-import", "authored"}, "Collision or LOD policy missing")
    budget = entry["budget"]
    require(set(budget) == {"near_triangles", "far_triangles", "surfaces", "materials", "texture_px"}
            and all(positive(v) for v in budget.values())
            and budget["far_triangles"] <= budget["near_triangles"], "Invalid budget units")
    owned = set()
    for source in entry["sources"]:
        check_source(source, files, root)
        require(not owned.intersection(source["files"]), "Conflicting source ownership")
        owned.update(source["files"])
    require(owned == files, "Unattributed file")
    stage = STAGES.index(entry["status"])
    if stage >= 1:
        require(entry["receipt"] in files and model in owned, "Missing build evidence")
        record = read(local(entry["receipt"], root))
        expected = fingerprint(model, root)["sha256"]
        require(any(o["file"] == PurePosixPath(model).name and o["sha256"] == expected
                    for o in record["outputs"]), "Unbound output hash")
    if stage >= 2:
        owner = entry["owner"]
        require(owner in files and owner.startswith(("scripts/", "scenes/"))
                and entry["target"] in local(owner, root).read_text(encoding="utf-8"),
                "Missing runtime binding")
    # Only a future reviewed change to this policy can add native approvals.
    require(stage < 3 and entry["approval"] is None, "No creator approvals recorded")
    return {"id": name, "model": model, "status": entry["status"], "files": len(files),
            "sha256": fingerprint(model, root)["sha256"]}


def validate(doc, root=ROOT):
    require(type(doc["schema"]) is int and doc["schema"] == 1 and isinstance(doc["assets"], list),
            "Unsupported schema")
    entries = {a["id"]: a for a in doc["assets"]}
    require(len(entries) == len(doc["assets"]), "Duplicate asset id")
    done, visiting, registered, result = set(), set(), set(), []

    def visit(key):
        require(key in entries and key not in visiting, f"Unresolved or cyclic dependency {key}")
        if key in done:
            return
        visiting.add(key)
        for dependency in entries[key]["depends"]:
            visit(dependency)
        result.append(check_entry(entries[key], root, registered))
        visiting.remove(key)
        done.add(key)

    for key in entries:
        visit(key)
    return result


if __name__ == "__main__":
    try:
        print(json.dumps(validate(read(HERE / "catalog.json")), indent=2))
    except (OSError, KeyError, ValueError, TypeError, AttributeError, IndexError) as exc:
        raise SystemExit(f"Asset Forge rejected catalog: {exc}")
