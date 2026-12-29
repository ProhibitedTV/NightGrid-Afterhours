"""Validate the Brickwater workstation receipt or a fresh local derivation."""
import argparse
import hashlib

from catalog import ROOT, HERE, SHA, local, read, require, validate
from geometry import image_extent

REFERENCE = ROOT / "docs/asset_forge/brickwater-materials.json"
OUTPUT = ROOT / "qa-output/forge-materials"
TILES = ("brick_wall_001", "blue_metal_plate")


def verify(data, directory=None):
    source = read(local("assets/pbr/polyhaven/SOURCE.json"))["assets"]
    require(data["schema"] == 1 and data["license"] == "CC0-1.0", "License or format")
    require(set(data["materials"]) == set(TILES), "Unexpected materials")
    require(data["neutral"] == {"ao": 1, "metalness": 0, "height": 0, "emission": 0},
            "Unexpected mask inference")
    require(data["trim"] == dict(left=TILES[0], right=TILES[1], interior_px=992, gutter=16),
            "Unexpected trim coordinates")
    require(data["channels"] == {"color": "RGB sRGB base color", "normal": "RGB linear tangent OpenGL +Y",
            "orm": "linear R ambient occlusion, G roughness, B metalness"}, "Channel assignment")
    layers = [(data["trims"], [2048, 1024])]
    for name in TILES:
        entry = data["materials"][name]
        require(entry["source"] == source[name]["page"] and entry["originals"] == source[name]["files"]
                and source[name]["license"] == "CC0 1.0", "Source mismatch")
        for record in entry["originals"].values():
            payload = local(record["file"]).read_bytes()
            require(len(payload) == record["bytes"] and hashlib.sha256(payload).hexdigest() == record["sha256"]
                    and image_extent(payload) == (2048, 2048), "Source mismatch")
        layers.append((entry["outputs"], [1024, 1024]))
    for layer, size in layers:
        require(set(layer) == set(data["channels"]), "Missing derived channel")
        for record in layer.values():
            digest = record["sha256"]
            require(SHA.fullmatch(digest) and record["px"] == size and 0 < record["bytes"] < 8*1024**2,
                    "Invalid derived texture metadata")
            if directory is not None:
                file = directory / (digest + ".png")
                require(not file.is_symlink(), "Unexpected link")
                raw = file.read_bytes()
                require(len(raw) == record["bytes"] and hashlib.sha256(raw).hexdigest() == digest
                        and list(image_extent(raw)) == size, "Derived file mismatch")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--live", action="store_true")
    validate(read(HERE / "catalog.json"))
    verify(read(REFERENCE))
    if parser.parse_args().live:
        verify(read(OUTPUT / "report.json"), OUTPUT)
    print("FORGE MAPS VERIFIED")
