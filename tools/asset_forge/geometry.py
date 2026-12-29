"""Static Forge delivery profile. Reuse the vehicle importer's binary readers."""
from __future__ import annotations

import json
import math
import re
import struct
import sys
from catalog import unique_fields

from catalog import HERE, ROOT, local, read, require, validate
sys.path.insert(0, str(ROOT / "tools"))
from vehicles.validate_gltf import _accessor, _load_asset


def index(value, items):
    require(type(value) is int and 0 <= value < len(items), "Invalid reference")
    return items[value]


def check_chunks(raw):
    require(len(raw) >= 28 and raw[:4] == b"glTF", "Invalid header")
    size, tag = struct.unpack_from("<I4s", raw, 12)
    require(size % 4 == 0 and tag == b"JSON" and 28+size <= len(raw), "Invalid JSON chunk")
    length, tag = struct.unpack_from("<I4s", raw, 20+size)
    require(length % 4 == 0 and tag == b"BIN\0" and 28+size+length == len(raw), "Invalid BIN chunk")


def graph(doc, sockets):
    require(not doc.get("extensionsRequired"), "Bake required extensions before registration")
    require(not doc.get("skins") and not doc.get("animations"), "Use the rig-specific intake")
    nodes = doc["nodes"]
    pending = list(index(doc["scene"], doc["scenes"])["nodes"])
    seen, names, referenced = set(), set(), []
    while pending:
        i = pending.pop()
        node = index(i, nodes)
        require(i not in seen, "Cycle or shared child")
        seen.add(i)
        name = node.get("name", "")
        require(name and name not in names and "skin" not in node, "Unnamed, duplicate or rigged node")
        require(not re.search(r"[-_$](?:conv)?col(?:only)?(?:[.0-9 ]*)$", name, re.I),
                "Static host owns collision")
        names.add(name)
        require("matrix" not in node and node.get("scale", [1]*3) == [1]*3
                and node.get("rotation", [0,0,0,1]) == [0,0,0,1], "Apply transforms before export")
        t = node.get("translation", [0]*3)
        require(len(t) == 3 and all(math.isfinite(x) and abs(x) <= 100 for x in t), "Invalid translation")
        if node.get("children"):
            require(t == [0]*3, "Translated parent changes pivot")
        if "mesh" in node:
            require(t == [0]*3, "Bake mesh pivot")
            index(node["mesh"], doc["meshes"])
            referenced.append(node["mesh"])
        pending.extend(node.get("children", []))
    require(len(seen) == len(nodes) and sorted(referenced) == list(range(len(doc["meshes"]))),
            "Detached geometry or socket")
    require(set(sockets) <= names, "Missing attachment socket")


def image_extent(data):
    if data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR":
        return struct.unpack_from(">II", data, 16)
    require(data[:2] == b"\xff\xd8", "Unsupported image")
    pos = 2
    while pos + 9 <= len(data) and data[pos] == 255:
        if data[pos+1] in (192, 193, 194):
            h, w = struct.unpack_from(">HH", data, pos+5)
            return w, h
        size = struct.unpack_from(">H", data, pos+2)[0]
        require(size >= 2, "Invalid JPEG segment")
        pos += 2+size
    raise ValueError("Missing JPEG dimensions")


def profile(path, budget, *, sockets=(), host=False, materials=(), registered=None):
    # Resolve companion URIs before the shared parser opens any buffers.
    if path.suffix == ".glb":
        raw = path.read_bytes()
        check_chunks(raw)
        spec = json.loads(raw[20:20+struct.unpack_from("<I",raw,12)[0]], object_pairs_hook=unique_fields)
        require(len(spec["buffers"]) == 1 and "uri" not in spec["buffers"][0], "Expected packed GLB")
    else:
        spec = read(path)
    for item in spec.get("buffers", []) + spec.get("images", []):
        if "uri" in item:
            name = item["uri"]
            require(re.fullmatch(r"[a-zA-Z0-9_-]+\.(bin|jpg|png)", name)
                    and not (path.parent/name).is_symlink(), "Unsafe or unsupported companion URI")
            if registered is not None:
                require(path.parent/name in registered, "Unregistered companion")
    doc, buffers = _load_asset(path)
    for rec, data in zip(doc["buffers"], buffers):
        require(type(rec["byteLength"]) is int and 0 < rec["byteLength"] <= len(data)
                and len(data)-rec["byteLength"] < 4, "Invalid buffer length")
    graph(doc, sockets)
    for view in doc["bufferViews"]:
        data = index(view["buffer"], buffers)
        offset, size = view.get("byteOffset", 0), view["byteLength"]
        require(type(offset) is int and type(size) is int and offset >= 0 and size > 0
                and offset+size <= doc["buffers"][view["buffer"]]["byteLength"], "Invalid buffer view")
    for a in doc["accessors"]:
        index(a["bufferView"], doc["bufferViews"])
        require(type(a["count"]) is int and 0 < a["count"] <= budget["near_triangles"]*3,
                "Invalid accessor count")
    images = list(materials)
    for image in doc.get("images", []):
        require("uri" in image, "Register image files separately")
        images.append(path.parent/image["uri"])
    for texture in doc.get("textures", []):
        index(texture["source"], doc["images"])
    for mat in doc.get("materials", []):
        for owner in (mat, mat.get("pbrMetallicRoughness", {})):
            for key, binding in owner.items():
                if key.endswith("Texture"):
                    index(binding["index"], doc["textures"])
                    require(binding.get("texCoord", 0) == 0, "Unregistered material UV")
    for image in images:
        dims = image_extent(image.read_bytes())
        require(min(dims)>0 and max(dims)<=budget["texture_px"], "Texture budget exceeded")
    material_count = len(doc.get("materials", []))
    require(material_count <= budget["materials"], "Material budget exceeded")
    triangles = surfaces = 0
    for mesh in doc["meshes"]:
        for p in mesh["primitives"]:
            require(p.get("mode", 4) == 4 and not p.get("targets"), "Static triangles required")
            if host:
                require("material" not in p and not material_count, "Host shader must own finish")
            else:
                index(p["material"], doc["materials"])
            def stream(ref, shape, components=(5126,)):
                accessor = index(ref, doc["accessors"])
                require(accessor["type"] == shape and accessor["componentType"] in components,
                        "Invalid accessor layout")
                return _accessor(doc, buffers, ref)
            attr = p["attributes"]
            positions = stream(attr["POSITION"], "VEC3")
            normals = stream(attr["NORMAL"], "VEC3")
            uv = stream(attr["TEXCOORD_0"], "VEC2")
            require(len(positions) == len(normals) == len(uv), "Stream length mismatch")
            for v, n, t in zip(positions, normals, uv):
                require(all(math.isfinite(x) and abs(x)<=100 for x in v) and
                        all(math.isfinite(x) for x in t) and .98<math.hypot(*n)<1.02,
                        "Nonfinite or invalid metric vertex")
            accessor = doc["accessors"][attr["POSITION"]]
            for key, fn in (("min", min), ("max", max)):
                require(len(accessor[key]) == 3 and all(abs(fn(col)-limit)<1e-5
                        for col,limit in zip(zip(*positions),accessor[key])), "False position bounds")
            if not host or "TANGENT" in attr:
                tangents = stream(attr["TANGENT"], "VEC4")
                require(len(tangents) == len(positions) and all(.98 < math.hypot(*t[:3]) < 1.02
                        and abs(t[3]) == 1 for t in tangents), "Invalid tangent frame")
            indices = [v[0] for v in stream(p["indices"], "SCALAR", (5121,5123,5125))]
            require(len(indices)%3 == 0 and max(indices)<len(positions), "Invalid triangle indices")
            for a,b,c in zip(*[iter(indices)]*3):
                x,y,z = (positions[b][j]-positions[a][j] for j in range(3))
                u,v,w = (positions[c][j]-positions[a][j] for j in range(3))
                cross = (y*w-z*v,z*u-x*w,x*v-y*u)
                size = math.hypot(*cross)
                require(size >= 1e-9, "Collapsed face")
                require(not all(sum(q*r for q,r in zip(cross,normals[i])) < -.2*size
                                for i in (a,b,c)), "Reversed winding")
            triangles += len(indices)//3
            surfaces += 1
    require(0 < triangles <= budget["near_triangles"] and 0 < surfaces <= budget["surfaces"],
            "Mesh budget exceeded")
    return dict(triangles=triangles,surfaces=surfaces,images=len(images),materials=material_count)


def report(doc):
    rows = validate(doc)
    entries = {a["id"]:a for a in doc["assets"]}
    for row in rows:
        entry = entries[row["id"]]
        require(entry["id"] == "brickwater.service-spine" and entry["collision"] == "host"
                and entry["lod"] == "godot-import", "Unregistered family profile")
        require(entry["geometry"]["pivot"] == [0,0,0] and entry["geometry"]["forward"] == "-Z"
                and entry["type"] == "architecture", "Incorrect service datum")
        path = local(entry["model"])
        settings = local(entry["model"]+".import").read_text()
        require("meshes/generate_lods=true" in settings and "meshes/ensure_tangents=true" in settings,
                "Missing import LOD or tangent generation")
        row["geometry"] = profile(path,entry["budget"],sockets=("MorrowServiceWorks",),host=True,
            registered={local(f["path"]) for f in entry["files"]},
            materials=[local(f) for f in entry["materials"] if f.endswith((".jpg",".png"))])
        receipt = read(local(entry["receipt"]))
        require(receipt["outputs"][0]["triangles"] == row["geometry"]["triangles"], "Incorrect face count")
        row["sources"] = entry["sources"]
        row["files"] = entry["files"]
        row["approval"] = None
    return rows


if __name__ == "__main__":
    print(json.dumps(report(read(HERE / "catalog.json")), indent=2))
