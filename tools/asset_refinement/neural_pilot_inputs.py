"""Prepare immutable paired neural worker benchmark cases from Night 1.

Read-only to existing production. No model loads, downloads, or approval.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import tempfile

CASES = (
    ("organic", "synaxis.office-plant-in-ceramic-pot.v1"),
    ("appliance", "synaxis.office-microwave-oven.v1"),
    ("thin-structure", "brickwater.metal-street-drainage-grate.v2"),
    ("arcade", "arcade.retro-upright-arcade-cabinet-unbranded.v1"),
)
FILES = ("concept.png", "image.json", "mesh.glb", "mesh.json")
ROOT = Path(__file__).resolve().parents[2]


def digest(path):
    with path.open("rb") as handle:
        return hashlib.file_digest(handle, "sha256").hexdigest()


def prepare(library, out):
    library, out = library.resolve(strict=True), out.resolve()
    if (out == ROOT or ROOT in out.parents or out in ROOT.parents
            or out == library or out in library.parents):
        raise ValueError("Choose separate candidate folder outside game checkout")
    if out.exists():
        raise FileExistsError(out)
    if Path("/mnt/z") in library.parents and not os.path.ismount("/mnt/z"):
        raise ValueError("NAS mount unavailable")
    raw = library / "visual-001" / "candidates"
    if raw in out.parents or out == raw or (library / "visual-001") in out.parents:
        raise ValueError("Never write to existing batch")
    records = []
    for case, key in CASES:
        folder = raw / key
        if any(not (folder / name).is_file() for name in FILES):
            raise ValueError("Missing existing source: " + key)
        image, mesh = (json.loads((folder / name).read_text()) for name in ("image.json", "mesh.json"))
        hashes = {name: digest(folder / name) for name in FILES}
        if (image["job"] != mesh["job"] or image["job"]["key"] != key
                or image["job"]["kind"] != "prop"
                or image["sha256"] != hashes["concept.png"]
                or mesh["sha256"] != hashes["mesh.glb"]
                or mesh["input_sha256"] != hashes["concept.png"]):
            raise ValueError("Source identity or hash mismatch: " + key)
        records.append({"id": case, "candidate": key, "files": hashes,
                        "image_model": image["model"], "mesh_model": mesh["model"]})
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".neural-pilot-", dir=out.parent) as tmp:
        stage = Path(tmp) / "batch"
        stage.mkdir()
        for record in records:
            target = stage / record["id"]
            target.mkdir()
            for name, expected in record["files"].items():
                src = raw / record["candidate"] / name
                shutil.copyfile(src, target / name)
                if digest(target / name) != expected or digest(src) != expected:
                    raise ValueError("Source changed while copying")
        (stage / "cases.json").write_text(json.dumps({
            "schema": 1, "status": "research-only", "production_enabled": False,
            "scope": "same existing SDXL inputs and TripoSR raw outputs",
            "cases": records}, indent=2, sort_keys=True) + "\n")
        if out.exists():
            raise FileExistsError(out)
        stage.rename(out)
    print("NEURAL_PILOT_INPUTS PASS:", len(records), "paired cases", out)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--library", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    args = p.parse_args()
    prepare(args.library, args.out)
