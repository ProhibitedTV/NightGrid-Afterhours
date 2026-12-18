"""Blender 4.5 LTS background build. See assets/models/nightgrid/residents/SOURCE.md."""
from copy import deepcopy
import gzip
import hashlib
import json
from pathlib import Path
import struct
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector, Quaternion

ROOT = Path(__file__).resolve().parents[2] / "assets/models/nightgrid"
OUT = ROOT / "residents"
EXT = Path(sys.argv[sys.argv.index("--") + 1])
# template, chin width, malar volume, nose width, body breadth, depth, hair lift,
# linear RGB multipliers for complexion, outerwear and hair
PROFILES = {
    "rigger": ("morrow_courier", .78, .48, .62, 1.10, 1.08, .2,
               (.45, .29, .22), (2.55, 1.08, .58), (1.2, .85, .75)),
    "technician": ("eli_brooks", -.58, -.34, -.55, .96, .97, .85,
                   (.89, .94, 1), (.77, 1.22, 1.18), (1.31, 1.06, .87)),
    "clerk": ("nina_bell", -.62, .71, .36, 1.04, 1.07, .4,
              (.65, .46, .34), (1.48, .63, .78), (.55, .45, .39)),
    "surveyor": ("owen_pike", -.73, -.58, .7, 1.05, 1.04, -.2,
                 (.97, .95, .85), (.79, .91, 1.04), (2.1, 2.35, 2.45)),
    "agent": ("nina_bell", .82, -.52, -.64, .93, .94, 1.2,
              (1, .95, .89), (.67, 1.16, .99), (1.5, 1.08, .76)),
    "dispatcher": ("mika_torres", .56, .55, -.45, 1.08, 1.1, .1,
                   (.37, .24, .19), (1.16, .95, .68), (.55, .49, .46)),
}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def uv_key(pair):
    return tuple(round(float(x), 5) for x in pair)


def lookup():
    # The game export splits UV seams and prunes covered skin. Recover hm08
    # indices from UV corners, skipping ambiguous or missing correspondences.
    tex = [None]
    mapping = {}
    for line in (EXT / "data/3dobjs/base.obj").read_text().splitlines():
        if line.startswith("vt "):
            tex.append(uv_key(line.split()[1:3]))
        if line.startswith("f "):
            for corner in line.split()[1:]:
                vertex, uv = map(int, corner.split("/")[:2])
                mapping.setdefault(tex[uv], set()).add(vertex - 1)
    return {k: v.pop() for k, v in mapping.items() if len(v) == 1}


def morph(mesh, indices, profile):
    _, chin, cheeks, nose, width, depth, lift, *_ = profile
    offsets = {}
    for target, strength in [("chin/chin-width", chin), ("nose/nose-width1", nose),
                             ("cheek/l-cheek-volume", cheeks), ("cheek/r-cheek-volume", cheeks)]:
        direction = "incr" if strength > 0 else "decr"
        with gzip.open(EXT / f"data/targets/{target}-{direction}.target.gz", "rt") as stream:
            for line in stream:
                i, x, y, z = line.split()
                delta = Vector((float(x), -float(z), float(y))) * (.1 * abs(strength))
                offsets[int(i)] = offsets.get(int(i), Vector()) + delta
    uv = mesh.uv_layers.active.data
    edits = {}
    for poly in mesh.polygons:
        if mesh.materials[poly.material_index].name != "Skin":
            continue
        for j in poly.loop_indices:
            key = indices.get(uv_key(uv[j].uv))
            if key in offsets:
                edits[mesh.loops[j].vertex_index] = offsets[key]
    assert len(edits) > 150, len(edits)
    for i, delta in edits.items():
        mesh.vertices[i].co += delta
    hair = {v for p in mesh.polygons if mesh.materials[p.material_index].name == "Hair" for v in p.vertices}
    crown = max(mesh.vertices[i].co.z for i in hair)
    for v in mesh.vertices:
        # Fit garments and underlying vertices together with a gradual waist
        # taper. Leave boots, head, wrist and shoulder attachments in place.
        taper = max(0, 1 - abs(v.co.z - 1.04) / .41) * max(0, min(1, (.34 - abs(v.co.x)) / .13))
        v.co.x *= 1 + taper * (width - 1)
        v.co.y *= 1 + taper * (depth - 1)
        if v.index in hair:
            v.co.z += lift * .025 * max(0, 1 - (crown - v.co.z) / .08) ** 2
    return len(edits)


def simplify(obj, profile):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    remove = [f for f in bm.faces if mesh.materials[f.material_index].name.startswith(
        ("Teeth", "Tongue", "Backpack", "Morrow Dispatch", "Neck scarf knot"))]
    bmesh.ops.delete(bm, geom=remove, context="FACES")
    bm.to_mesh(mesh)
    bm.free()
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    modifier = obj.modifiers.new("Background topology", "DECIMATE")
    modifier.ratio = .50
    modifier.use_collapse_triangulate = True
    bpy.ops.object.modifier_move_to_index(modifier=modifier.name, index=0)
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    # Bake brighter textile dyes and grey hair into the source albedo in
    # texture space. glTF baseColorFactor alone is limited to [0, 1].
    dyes = {}
    for material in mesh.materials:
        if material.name in ("Techwear jacket", "Suit jacket", "Hair"):
            for node in material.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image.colorspace_settings.name == "sRGB":
                    dyes[node.image.name] = profile[-1 if material.name == "Hair" else -2]
    assert len(dyes) == 2, dyes
    for image in bpy.data.images:
        limit = 512 if image.name.startswith(("skin_", "hair_", "gen_")) else 256
        if max(image.size) > limit:
            image.scale(limit, limit)
        if image.name in dyes:
            pixels = np.empty(len(image.pixels), dtype=np.float32)
            image.pixels.foreach_get(pixels)
            rgb = pixels.reshape(-1, 4)[:, :3]
            rgb *= dyes[image.name]
            image.pixels.foreach_set(pixels.clip(0, 1))
        if image.is_dirty:
            image.pack()


def gesture_tracks():
    # The previous street actor uses the same Y-up arm/neck joint axes but
    # different bone names, rest rotations, proportions and quantization.
    path = ROOT / "pedestrians/casual-walker.glb"
    assert digest(path) == "35406a5902ff654d8868468d3aa7f3dc5e5f2b7c916ef385485e9f2e39835c48"
    raw = path.read_bytes()
    size = struct.unpack_from("<I", raw, 12)[0]
    source = json.loads(raw[20:20+size])
    binary = raw[28+size:]
    names = {"head": "Head", "neck": "Neck", "shoulder_R": "RightShoulder",
             "upperarm_R": "RightArm", "forearm_R": "RightForeArm", "hand_R": "RightHand"}

    def values(index, fmt):
        item = source["accessors"][index]
        view = source["bufferViews"][item["bufferView"]]
        start = item.get("byteOffset", 0) + view.get("byteOffset", 0)
        assert "byteStride" not in view
        return struct.iter_unpack(fmt, binary[start:start+item["count"]*struct.calcsize(fmt)])

    for clip in source["animations"]:
        if clip["name"] not in ("wave", "look_around"):
            continue
        for channel in clip["channels"]:
            target = channel["target"]
            key = source["nodes"][target["node"]]["name"]
            if target["path"] != "rotation" or key not in names:
                continue
            if clip["name"] == "look_around" and key not in ("head", "neck"):
                continue
            sampler = clip["samplers"][channel["sampler"]]
            assert source["accessors"][sampler["output"]]["componentType"] == 5122
            times = [t for t, in values(sampler["input"], "<f")]
            poses = [Quaternion((w, x, y, z)).normalized() for x, y, z, w in values(sampler["output"], "<4h")]
            yield clip["name"], names[key], [t-times[0] for t in times], poses


def add_gestures(scene, blob):
    binary = bytearray(blob[8:])
    idle = next(a for a in scene["animations"] if a["name"].lower() == "idle")

    def append(values, kind):
        start = len(binary)
        for row in values:
            binary.extend(struct.pack("<" + "f"*len(row), *row))
        item = dict(bufferView=len(scene["bufferViews"]), componentType=5126, count=len(values), type=kind)
        if kind == "SCALAR":
            item.update(min=values[0], max=values[-1])
        scene["bufferViews"].append(dict(buffer=0, byteOffset=start, byteLength=len(binary)-start))
        scene["accessors"].append(item)
        return len(scene["accessors"]) - 1

    clips = {}
    for name, bone, times, poses in gesture_tracks():
        if name not in clips:
            clips[name] = deepcopy(idle)
            clips[name]["name"] = name
        clip = clips[name]
        channel = next(c for c in clip["channels"] if c["target"]["path"] == "rotation"
                       and scene["nodes"][c["target"]["node"]]["name"] == bone)
        sampler = clip["samplers"][channel["sampler"]]
        item = scene["accessors"][sampler["output"]]
        view = scene["bufferViews"][item["bufferView"]]
        assert item["componentType"] == 5126
        x, y, z, w = struct.unpack_from("<4f", binary, view.get("byteOffset", 0)+item.get("byteOffset", 0))
        offset = poses[0].inverted() @ Quaternion((w, x, y, z))
        keys = []
        for pose in poses:
            q = (pose @ offset).normalized()
            keys.append([q.x, q.y, q.z, q.w])
        sampler["input"] = append([[t] for t in times], "SCALAR")
        sampler["output"] = append(keys, "VEC4")
    scene["animations"].extend(clips.values())
    scene["buffers"][0]["byteLength"] = len(binary)
    return struct.pack("<I4s", len(binary), b"BIN") + binary


def finish(path, profile):
    raw = path.read_bytes()
    size = struct.unpack_from("<I", raw, 12)[0]
    scene = json.loads(raw[20:20+size])
    blob = raw[20+size:]
    assert len(scene["skins"]) == len(scene["meshes"]) == 1
    assert len(scene["skins"][0]["joints"]) >= 60
    assert {a["name"].lower() for a in scene["animations"]} == {"idle", "walk"}
    blob = add_gestures(scene, blob)
    assert all("bufferView" in i for i in scene["images"])
    count = 0
    for primitive in scene["meshes"][0]["primitives"]:
        assert {"POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0"} <= primitive["attributes"].keys()
        count += scene["accessors"][primitive["indices"]]["count"] // 3
    skin = profile[-3]
    for material in scene["materials"]:
        name = material["name"]
        pbr = material["pbrMetallicRoughness"]
        if name.startswith("Suit trousers"):
            pbr["baseColorFactor"] = [.42, .44, .49, 1.]
        if name in ("Skin", "Hair", "Techwear jacket", "Suit jacket"):
            assert "baseColorTexture" in pbr
            if name != "Skin":
                continue
            factor = pbr.get("baseColorFactor", [1.] * 4)
            pbr["baseColorFactor"] = [min(1., v*c) for v, c in zip(factor, skin)] + [factor[3]]
    data = json.dumps(scene, separators=(",", ":")).encode()
    data += b" " * (-len(data) % 4)
    path.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 20+len(data)+len(blob), len(data), b"JSON") + data + blob)
    return count


def build(name, profile, indices):
    template = profile[0]
    if template == "morrow_courier":
        source = ROOT / "courier/morrow_courier.glb"
        expected = "bea46cabc9cf7389aee3d304e6fb42fd81fb669e6957a8f2df59e22a023e906c"
    else:
        source = ROOT / f"synaxis_staff/{template}.glb"
        expected = json.loads(source.with_name(template+"_source.json").read_text())["sha256"]
    assert digest(source) == expected
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    obj, = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.vertex_groups]
    obj.name = obj.data.name = name
    edits = morph(obj.data, indices, profile)
    simplify(obj, profile)
    for action in list(bpy.data.actions):
        if action.name.lower() not in ("idle", "walk"):
            bpy.data.actions.remove(action)
    path = OUT / (name + ".glb")
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_animation_mode="ACTIONS",
                              export_frame_range=False, export_force_sampling=True, export_yup=True)
    count = finish(path, profile)
    print("RESIDENT", name, count, edits, path.stat().st_size)
    return dict(source=template, source_sha256=expected, triangles=count, morph_vertices=edits, sha256=digest(path))


if __name__ == "__main__":
    assert 'version = "2.0.18"' in (EXT / "blender_manifest.toml").read_text()
    OUT.mkdir(exist_ok=True)
    table = lookup()
    records = {name: build(name, profile, table) for name, profile in PROFILES.items()}
    (OUT / "manifest.json").write_text(json.dumps(records, indent=2)+"\n", newline="\n")
