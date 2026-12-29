"""Drop exactly collapsed index triples from the service spine's Blender export."""
import json
import struct


def clean(raw):
    magic, version, total, length, tag = struct.unpack_from("<4sIII4s", raw)
    if (magic, version, total, tag) != (b"glTF", 2, len(raw), b"JSON"):
        raise ValueError("Unexpected GLB")
    doc = json.loads(raw[20:20+length])
    size, kind = struct.unpack_from("<I4s", raw, 20+length)
    buffer = raw[28+length:]
    if kind != b"BIN\0" or size != len(buffer) or len(doc["buffers"]) != 1:
        raise ValueError("Expected a single packed binary")
    mesh, = doc["meshes"]
    primitive, = mesh["primitives"]
    accessor = doc["accessors"][primitive["indices"]]
    positions = doc["accessors"][primitive["attributes"]["POSITION"]]
    view = doc["bufferViews"][accessor["bufferView"]]
    vertices = doc["bufferViews"][positions["bufferView"]]
    start = view["byteOffset"]
    if (view != doc["bufferViews"][-1] or view["byteLength"] != 2*accessor["count"]
            or start + view["byteLength"] != doc["buffers"][0]["byteLength"]
            or accessor["componentType"] != 5123 or positions["componentType"] != 5126
            or positions["type"] != "VEC3" or vertices.get("byteStride", 12) != 12
            or accessor.get("byteOffset") or positions.get("byteOffset")
            or accessor["count"] % 3 or primitive.get("mode", 4) != 4):
        raise ValueError("Unexpected service spine layout")
    data = bytearray(buffer[:start])
    points = list(struct.iter_unpack("<3f", buffer[vertices.get("byteOffset", 0):][:12*positions["count"]]))
    removed = 0
    for a, b, c in struct.iter_unpack("<3H", buffer[start:start+view["byteLength"]]):
        x, y, z = (points[b][i]-points[a][i] for i in range(3))
        u, v, w = (points[c][i]-points[a][i] for i in range(3))
        if (y*w-z*v, z*u-x*w, x*v-y*u) == (0, 0, 0):
            removed += 1
        else:
            data.extend(struct.pack("<3H", a, b, c))
    if not removed:
        return raw, 0
    accessor["count"] -= 3*removed
    view["byteLength"] = len(data)-start
    doc["buffers"][0]["byteLength"] = len(data)
    data.extend(b"\0" * (-len(data) % 4))
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    header = struct.pack("<4sIII4s", b"glTF", 2, 28+len(text)+len(data), len(text), b"JSON")
    return header + text + struct.pack("<I4s", len(data), b"BIN\0") + data, removed
