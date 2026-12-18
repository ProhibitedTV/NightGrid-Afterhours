"""Validate the Assembly motor pool and the imported articulation contract."""
import hashlib
import json
from pathlib import Path

from validate_gltf import inspect, verify_manifest, _load_asset

ROOT = Path(__file__).resolve().parents[2] / "assets/models/nightgrid"
BODIES = ("kite_rs", "tor_t4", "regent_lx", "relay_c8")
AXLES = {"kite_rs": (-1.24, 1.235, .308), "tor_t4": (-1.682, 1.568, .408),
         "regent_lx": (-1.55, 1.46, .354), "relay_c8": (-1.756, 1.661, .361),
         "vesper_v2_lod0": (-1.38, 1.33, .365), "kestrel_s6_utility": (-1.4, 1.43, .365)}
RIG = ("WheelFL", "WheelFR", "WheelRL", "WheelRR", "DoorHingeL", "DoorHingeR",
       "HeadlampL", "HeadlampR", "TaillampL", "TaillampR", "AudioMotor",
       "SeatDriver", "SeatPassenger", "CameraDriver")


def verify(path, nodes, triangles):
    info = inspect(path, max_triangles=triangles, required_nodes=nodes)
    if not path.with_suffix(".glb.import").exists():
        raise ValueError(f"Missing Godot import for {path.name}")
    if path.parent.name != 'driver' and path.stem in AXLES:
        front, rear, tire = AXLES[path.stem]
        scene, _ = _load_asset(path)
        sockets = {node["name"]: node.get("translation") for node in scene["nodes"]}
        for axle, z in (("F", front), ("R", rear)):
            left, right = [sockets["Wheel" + axle + side] for side in "LR"]
            if left[0] >= 0 or abs(left[0] + right[0]) > .001:
                raise ValueError(f"{path.name} off-centre axle")
            for x, y, longitudinal in (left, right):
                if abs(y - tire) > .001 or abs(longitudinal - z) > .001:
                    raise ValueError(f"{path.name} mismatched rolling datum at {x}")
    print(path.name, info["triangles"], "triangles")


def main():
    pool = ROOT / "motor_pool"
    index = json.loads((pool / "source.json").read_text(encoding="utf-8"))
    for name in (*BODIES, "wheel_sets"):
        path = pool / (name + ".glb")
        if hashlib.sha256(path.read_bytes()).hexdigest() != index[name]["sha256"]:
            raise ValueError(f"{name} failed provenance check")
        if name == "wheel_sets":
            verify(path, ("Commercial", "Rally"), 12000)
        else:
            verify(path, RIG + ("DoorSkinL", "DoorSkinR"), 48000)
    rubber = json.loads((pool / "rubber.json").read_text(encoding="utf-8"))
    if hashlib.sha256((pool / "rubber.png").read_bytes()).hexdigest() != rubber["sha256"]:
        raise ValueError("Incorrect tire relief texture")
    if "mipmaps/generate=true" not in (pool / "rubber.png.import").read_text():
        raise ValueError("Tire details require mipmaps")
    rear = pool / "rear_hardware.glb"
    manifest = json.loads((pool / "rear_hardware.json").read_text(encoding="utf-8"))
    if hashlib.sha256(rear.read_bytes()).hexdigest() != manifest["sha256"]:
        raise ValueError("Rear panel digest mismatch")
    verify(rear, (*BODIES, "cinder_r9", "vesper_v2", "kestrel_s6"), 12000)
    scene, _ = _load_asset(rear)
    for mesh in scene["meshes"]:
        names = [scene["materials"][p["material"]]["name"] for p in mesh["primitives"]]
        if names.count("StopRail") != 1:
            raise ValueError("Each rear assembly needs exactly one stop-light channel")
    driver = ROOT / "driver"
    inventory = json.loads((driver / "source.json").read_text(encoding="utf-8"))["files"]
    for model in (*BODIES, "kestrel_s6", "cinder_r9", "vesper_v2"):
        verify(driver / (model + ".glb"), ("Fascia", "Handwheel", "MirrorL", "MirrorR", "Blade",
                                          "Eye", "ScreenFoot", "Header"), 19000)
        if model + ".glb" not in inventory:
            raise ValueError(f"{model} missing from driver manifest")
    for name, digest in inventory.items():
        asset = driver / name
        if hashlib.sha256(asset.read_bytes()).hexdigest() != digest:
            raise ValueError(f"{name} differs from driver manifest")
        if name.endswith(".png") and "mipmaps/generate=true" not in Path(str(asset)+".import").read_text():
            raise ValueError(f"{name} needs mipmaps")
    trim = json.loads((pool / "finish.json").read_text(encoding="utf-8"))
    for name, sha in trim["files"].items():
        asset = pool / name
        if hashlib.sha256(asset.read_bytes()).hexdigest() != sha:
            raise ValueError(f"{name} differs from the finish manifest")
        if name.endswith(".png") and "mipmaps/generate=true" not in Path(str(asset)+".import").read_text():
            raise ValueError(f"{name} needs mipmaps")
    verify(pool / "finish.glb", (*BODIES,"kestrel_s6","vesper_v2","cinder_r9"), 14000)
    for family, stem, limit in (("kestrel_s6_utility", "kestrel_s6_utility", 8000),
                                ("vesper_v2", "vesper_v2_lod0", 32000)):
        path = ROOT / family / (stem + ".glb")
        verify_manifest(path.parent / "source.json", path)
        verify(path, RIG, limit)


if __name__ == "__main__":
    main()
