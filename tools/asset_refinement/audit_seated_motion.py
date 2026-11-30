"""Read-only GLB motion compatibility inventory. No export or retargeting."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import struct

import character_candidates as cc

# Exact Ara joint names, not speculative cross-rig mappings.
ARM = {side: {side + name for name in ("Shoulder", "Arm", "ForeArm", "Hand")}
       for side in ("Left", "Right")}
ACTIVITIES = {
    "TYPE": ("typing", "type", "keyboard"),
    "READ": ("reading", "read"),
    "SCROLL": ("scroll", "phone", "tablet", "device"),
    "SIP": ("drink", "sip"),
    "CHAT": ("talk", "conversation", "chat"),
}


def unpack_glb(raw):
    magic, version, length = struct.unpack_from("<4sII", raw)
    if magic != b"glTF" or version != 2 or length != len(raw):
        raise ValueError("Invalid GLB header")
    chunks = {}
    cursor = 12
    while cursor < length:
        size, kind = struct.unpack_from("<II", raw, cursor)
        cursor += 8
        if size % 4 or cursor + size > length or kind in chunks:
            raise ValueError("Invalid GLB chunk")
        chunks[kind] = raw[cursor:cursor+size]
        cursor += size
    return json.loads(chunks[0x4E4F534A]), chunks[0x004E4942]


def floats(doc, binary, index, shape):
    a = doc["accessors"][index]
    widths = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}
    width = widths[shape]
    if a["componentType"] != 5126 or a["type"] != shape or "sparse" in a:
        raise ValueError("Unsupported animation accessor")
    view = doc["bufferViews"][a["bufferView"]]
    if view.get("buffer", 0) != 0:
        raise ValueError("External animation buffer")
    stride = view.get("byteStride", width*4)
    count = a["count"]
    start = view.get("byteOffset", 0)
    offset = start + a.get("byteOffset", 0)
    end = offset + (count-1)*stride + width*4
    if not 0 < count <= 100000 or stride < width*4 or offset < start or start < 0 or end > min(len(binary), start+view["byteLength"]):
        raise ValueError("Invalid animation bounds")
    values = [struct.unpack_from("<"+"f"*width, binary, offset+i*stride) for i in range(count)]
    if any(not math.isfinite(v) for row in values for v in row):
        raise ValueError("Nonfinite animation data")
    return values


def rig_signature(doc):
    nodes = doc["nodes"]
    joints = doc["skins"][0]["joints"]
    names = [nodes[i].get("name", "") for i in joints]
    if not all(names) or len(set(names)) != len(names):
        raise ValueError("Ambiguous joint names")
    parent = {}
    for i, node in enumerate(nodes):
        for child in node.get("children", []):
            if child in parent:
                raise ValueError("Ambiguous joint hierarchy")
            parent[child] = i
    # Conservative same-rest-hierarchy fingerprint; not a skin-weight or bind
    # matrix certificate. Differences require explicit retarget review.
    rows = []
    for i in joints:
        n = nodes[i]
        chain = []
        cursor = i
        while cursor in parent:
            cursor = parent[cursor]
            if cursor in chain:
                raise ValueError("Cyclic hierarchy")
            chain.append(cursor)
        rows.append({"name": n["name"], "ancestors": [
            {k: nodes[j].get(k) for k in ("name","matrix","translation","rotation","scale")}
            for j in chain], "rest": {k: n.get(k) for k in ("matrix","translation","rotation","scale")}})
    return hashlib.sha256(json.dumps(sorted(rows, key=lambda r:r["name"]), sort_keys=True).encode()).hexdigest()


def motion_rows(doc, binary):
    nodes = doc["nodes"]
    joints = set(doc["skins"][0]["joints"])
    result = []
    for anim in doc.get("animations", []):
        name = anim.get("name", "")
        lower = re.sub(r"[^a-z0-9]+", " ", name.lower())
        activities = [role for role, keys in ACTIVITIES.items() if any(k in lower.split() for k in keys)]
        moved = set()
        duration = 0.0
        for channel in anim.get("channels", []):
            target = channel["target"]
            node = target.get("node")
            path = target.get("path")
            if node not in joints or path not in ("rotation", "translation"):
                continue
            sampler = anim["samplers"][channel["sampler"]]
            if sampler.get("interpolation", "LINEAR") not in ("LINEAR", "STEP"):
                # Never infer movement from cubic tangent values.
                continue
            times = [v[0] for v in floats(doc, binary, sampler["input"], "SCALAR")]
            values = floats(doc, binary, sampler["output"], "VEC4" if path == "rotation" else "VEC3")
            if len(times) != len(values) or times[0] < 0 or any(b <= a for a,b in zip(times,times[1:])):
                raise ValueError("Invalid animation timestamps")
            duration = max(duration, times[-1]-times[0])
            first = values[0]
            def different(v):
                direct = sum((a-b)**2 for a,b in zip(first,v))
                if path == "rotation":
                    direct = min(direct, sum((a+b)**2 for a,b in zip(first,v)))
                return direct > 1e-8
            if any(different(v) for v in values[1:]):
                moved.add(nodes[node]["name"])
        arm_coverage = {side: sorted(moved & bones) for side,bones in ARM.items()}
        result.append({"clip":name,"activity_name_hints":activities,
                       "duration_seconds":duration,"moving_joints":sorted(moved),
                       "moving_arm_joints":arm_coverage,
                       "bilateral_arm_motion":all(len(v)>=2 for v in arm_coverage.values()),
                       "seated_posture_proven":False,"contact_proven":False})
    return result


def inspect(path):
    evidence = cc.inspect_glb(path, ())
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != evidence["sha256"]:
        raise ValueError("Model changed during inspection")
    doc, binary = unpack_glb(raw)
    return {"path":str(path),"sha256":evidence["sha256"],
            "rest_hierarchy_fingerprint":rig_signature(doc),
            "clips":motion_rows(doc,binary)}


def audit(paths):
    results = {}
    for path in paths:
        row = inspect(path)
        if row["sha256"] in results:
            results[row["sha256"]]["duplicate_paths"].append(row["path"])
        else:
            row["duplicate_paths"] = []
            results[row["sha256"]] = row
    return {"schema":1,"promotion_approved":False,
            "scope":"exact model hashes, rest hierarchy and actual nonconstant joint keys; not retarget or contact acceptance",
            "models":list(results.values())}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("models", nargs="+", type=Path)
    args = parser.parse_args()
    print(json.dumps(audit(args.models), indent=2, sort_keys=True))
