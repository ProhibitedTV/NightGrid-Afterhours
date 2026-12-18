"""Generate NightGrid's original Tide Marks flight. Python 3, no external inputs."""
import json
import math
from pathlib import Path
import struct
import sys

# Radius profiles in metres. Three original silhouettes, each designed for the same shelf.
PROFILES = (
    ((0, .033), (.008, .039), (.026, .040), (.154, .040), (.175, .039), (.190, .033),
     (.208, .016), (.245, .015), (.246, .018), (.260, .018), (.266, .016)),
    ((0, .024), (.006, .031), (.025, .035), (.154, .035), (.183, .033), (.211, .027),
     (.233, .016), (.291, .011), (.293, .014), (.309, .014), (.315, .012)),
    ((0, .029), (.009, .036), (.041, .038), (.123, .043), (.171, .043), (.196, .039),
     (.218, .019), (.258, .015), (.260, .020), (.278, .020), (.284, .017)),
)
GLASS = ((.16, .045, .033), (.028, .165, .14), (.155, .09, .032))
LABEL = ((.52, .082, .103), (.075, .33, .31), (.043, .12, .31))
FOIL = ((.64, .34, .13), (.65, .56, .31), (.47, .55, .63))
INK = (.82, .73, .53)
SIDES = 32
positions, normals, colors, indices = [], [], [], []


def radius(profile, y):
    for (low, a), (high, b) in zip(profile, profile[1:]):
        if y <= high:
            return a + (b - a) * (y - low) / (high - low)
    return profile[-1][1]


def signed_power(a, power):
    return math.copysign(abs(a) ** power, a)


def point(x, y, z, nx, ny, nz, color):
    positions.append((x, y, z))
    n = math.sqrt(nx * nx + ny * ny + nz * nz)
    normals.append((nx / n, ny / n, nz / n))
    colors.append(color)
    return len(positions) - 1


def tint(i, t, j):
    # Two sculpted foil rings, a geometric wrap and an original tide glyph.
    band = min(j, SIDES - j)
    if t >= .930:
        return tuple(c * (.84 if j % 2 else 1) for c in FOIL[i])
    if .871 <= t <= .89:
        return FOIL[i]
    if .275 <= t <= .584:
        if .286 <= t <= .310 or .548 <= t <= .574:
            return FOIL[i]
        glyph = ((band <= 2 and .409 <= t <= .484)
                 or (band <= 4 and .427 <= t <= .462)
                 or (band <= 4 and .361 <= t <= .378))
        if glyph:
            return INK
        return LABEL[i]
    heel = .71 if t < .07 else 1
    return tuple(c * heel for c in GLASS[i])


def bottle(i, profile):
    height = profile[-1][0]
    bands = (.267, .277, .285, .291, .307, .314, .352, .364, .374, .383,
             .402, .413, .429, .458, .469, .482, .492, .541, .553, .571, .579,
             .587, .863, .876, .886, .897, .926, .935, .98)
    rings = sorted({y for y, _ in profile} | {height * t for t in bands})
    power, aspect, twist = ((.48, .78, -.12), (1.0, .91, .17), (.73, .74, -.05))[i]
    start = len(positions)
    center_x = (i - 1) * .121
    for y in rings:
        r = radius(profile, y)
        lo, hi = max(0, y - .002), min(height, y + .002)
        slope = (radius(profile, hi) - radius(profile, lo)) / (hi - lo)
        for j in range(SIDES):
            a = math.tau * j / SIDES
            vx = signed_power(math.sin(a), power)
            vz = signed_power(math.cos(a), power) * aspect
            x = vx * math.cos(twist) + vz * math.sin(twist)
            z = vz * math.cos(twist) - vx * math.sin(twist)
            point(center_x + r*x, y, r*z, x, -slope, z/(aspect*aspect), tint(i, y/height, j))
    for k in range(len(rings) - 1):
        for j in range(SIDES):
            a = start + k * SIDES + j
            b = start + k * SIDES + (j + 1) % SIDES
            indices.extend((a, b, a+SIDES, b, b+SIDES, a+SIDES))
    for top in (False, True):
        y = height if top else 0
        center = point(center_x, y, 0, 0, 1 if top else -1, 0, FOIL[i] if top else GLASS[i])
        rim = start + ((len(rings) - 1) * SIDES if top else 0)
        for j in range(SIDES):
            a, b = rim+j, rim+(j+1)%SIDES
            indices.extend((center, a, b) if top else (center, b, a))


for number, shape in enumerate(PROFILES):
    bottle(number, shape)

blob = bytearray()
views, accessors = [], []


def add(array, fmt, kind, component, target, bounds=False):
    while len(blob) % 4:
        blob.append(0)
    begin = len(blob)
    for row in array:
        blob.extend(struct.pack(fmt, *row))
    views.append({"buffer": 0, "byteOffset": begin, "byteLength": len(blob)-begin, "target": target})
    info = {"bufferView": len(views)-1, "componentType": component, "count": len(array), "type": kind}
    if bounds:
        info["min"] = [min(v) for v in zip(*array)]
        info["max"] = [max(v) for v in zip(*array)]
    accessors.append(info)
    return len(accessors)-1


attrs = {
    "POSITION": add(positions, "<3f", "VEC3", 5126, 34962, True),
    "NORMAL": add(normals, "<3f", "VEC3", 5126, 34962),
    "COLOR_0": add(colors, "<3f", "VEC3", 5126, 34962),
}
assert max(indices) < len(positions) < 65536
index = add([(x,) for x in indices], "<H", "SCALAR", 5123, 34963)
while len(blob) % 4:
    blob.append(0)
gltf = {
    "asset": {"version": "2.0", "generator": "NightGrid original bottle lathe"},
    "scene": 0, "scenes": [{"nodes": [0]}],
    "nodes": [{"name": "TideMarksOriginal", "mesh": 0}],
    "meshes": [{"name": "Original house bottle flight", "primitives": [
        {"attributes": attrs, "indices": index, "material": 0}
    ]}],
    "materials": [{"name": "House enamel and foil", "pbrMetallicRoughness": {
        "baseColorFactor": [1,1,1,1], "roughnessFactor": .31, "metallicFactor": .10}}],
    "buffers": [{"byteLength": len(blob)}],
    "bufferViews": views, "accessors": accessors,
}
meta = json.dumps(gltf, separators=(",", ":")).encode()
meta += b" " * ((-len(meta)) % 4)
out = Path(sys.argv[1] if len(sys.argv) > 1 else "assets/bar/tide_marks_original.glb")
out.parent.mkdir(parents=True, exist_ok=True)
out.write_bytes(struct.pack("<4sII", b"glTF", 2, 28+len(meta)+len(blob))
                + struct.pack("<I4s", len(meta), b"JSON") + meta
                + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
print(f"Original flight: {len(positions)} vertices, {len(indices)//3} triangles, {out.stat().st_size} bytes")
