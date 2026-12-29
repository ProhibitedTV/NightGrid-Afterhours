"""Run a fixed, local Blender recipe twice and retain one reproducible GLB."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from catalog import HERE, ROOT, read, require
sys.path.insert(0, str(ROOT / "tools"))
from vehicles.validate_gltf import inspect, _load_asset
from geometry import profile

RECIPE = HERE / "service-bracket.json"
SCRIPT = HERE / "bracket_blender.py"
VERSIONS = ("4.5.0", "5.3.0")
SOCKETS = ("SocketWall", "SocketPipe")


def validate(recipe):
    require(set(recipe) == {"schema", "id", "blender", "seed", "dimensions_m",
                            "bore_m", "lip_m", "segments"}, "Invalid recipe fields")
    require(type(recipe["schema"]) is int and recipe["schema"] == 1
            and recipe["id"] == "service-bracket", "Unknown recipe")
    require(recipe["blender"] in VERSIONS, "Unsupported Blender pin")
    require(type(recipe["seed"]) is int and 0 <= recipe["seed"] < 2**32, "Invalid seed")
    require(type(recipe["segments"]) is int and recipe["segments"] in (32, 64, 128), "Invalid resolution")
    dimensions = recipe["dimensions_m"]
    lip, bore = recipe["lip_m"], recipe["bore_m"]
    require(isinstance(dimensions, list) and len(dimensions) == 3
            and all(type(x) in (int, float) and math.isfinite(x) and .001 <= x <= 2
                    for x in [*dimensions, lip, bore]), "Invalid metric dimensions")
    x, y, z = dimensions
    require(min(x, y) > bore + 8*lip and 6*lip < z, "Bore or chamfer does not fit")


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def build(executable, recipe, base):
    validate(recipe)
    path = shutil.which(executable)
    require(path is not None, "Blender unavailable")
    version = subprocess.check_output([path, "--version"], text=True, timeout=30).splitlines()[0]
    require(version == "Blender " + recipe["blender"], "Wrong Blender version")
    base.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=base) as work:
        tmp = Path(work)
        spec = tmp / "recipe.json"
        spec.write_text(json.dumps(recipe, sort_keys=True), encoding="utf-8")
        options = ["--background", "--factory-startup", "--disable-autoexec", "--python-exit-code", "1"]
        files = []
        for turn in range(2):
            directory = tmp / str(turn)
            directory.mkdir()
            output = directory / "service-bracket.glb"
            subprocess.run([path, *options, "--python", str(SCRIPT), "--", str(spec), str(output)],
                           cwd=directory, check=True, timeout=180)
            files.append(output)
        digest = sha(files[0])
        require(sha(files[1]) == digest, "Rebuilds differ")
        stats = inspect(files[0], max_triangles=3200, required_nodes=SOCKETS)
        profile(files[0], {"near_triangles": 3200, "surfaces": 1, "materials": 1,
                           "texture_px": 1024}, sockets=SOCKETS)
        doc, _ = _load_asset(files[0])
        pbr = doc["materials"][0]["pbrMetallicRoughness"]
        require(abs(pbr["metallicFactor"] - .84) < 1e-5
                and abs(pbr["roughnessFactor"] - (.38 + recipe["seed"] % 9 * .01)) < 1e-5,
                "Brushed alloy finish lost during export")
        nodes = {n["name"]: n for n in doc["nodes"]}
        for name, depth in zip(SOCKETS, (0, recipe["dimensions_m"][2])):
            pos = nodes[name].get("translation", [0, 0, 0])
            require(math.dist(pos, (0, 0, depth)) < 1e-5 and "mesh" not in nodes[name],
                    "Wrong attachment")
        stats["path"] = files[0].name
        require(stats["triangles"] == recipe["segments"]*24, "Lost faces")
        low, high = stats["bounds_min"], stats["bounds_max"]
        w, h, d = recipe["dimensions_m"]
        expected = [-w/2, -h/2, 0, w/2, h/2, d]
        require(all(abs(x-y) < .00001 for x, y in zip(low+high, expected)), "Wrong axes or pivot")
        receipt = {"status": "candidate", "engine": version, "options": options,
                   "recipe": recipe, "recipe_sha256": sha(spec),
                   "author_sha256": hashlib.sha256(SCRIPT.read_bytes().replace(b"\r\n", b"\n")).hexdigest(),
                   "outputs": [{"file": files[0].name, "sha256": digest, "bytes": files[0].stat().st_size}],
                   "geometry": stats, "sockets": list(SOCKETS), "identical_builds": 2}
        key = hashlib.sha256(json.dumps(receipt, sort_keys=True).encode()).hexdigest()
        dest = base / key
        if dest.exists():
            require(sha(dest / files[0].name) == digest and read(dest / "receipt.json") == receipt,
                    "Existing build differs. Refusing to replace it")
        else:
            (files[0].parent / "receipt.json").write_text(json.dumps(receipt, indent=2)+"\n", encoding="utf-8")
            files[0].parent.rename(dest)
        return dest


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--blender", default="blender")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--pin", choices=VERSIONS)
    args = parser.parse_args()
    recipe = read(RECIPE)
    if args.pin:
        recipe["blender"] = args.pin
    validate(recipe)
    if not args.check:
        print(build(args.blender, recipe, ROOT / "qa-output/asset-forge"))
