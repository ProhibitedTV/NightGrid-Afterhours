"""Blender 5.3, factory startup. Original fittings in metres, Godot Y up.
Run blender -b --factory-startup --python-exit-code 1 -P tools/art/forge_slip.py
"""
import hashlib
import json
from math import cos, sin, pi
from pathlib import Path
import struct
import zlib

import bpy
import numpy as np
from mathutils import Vector

out = Path(__file__).resolve().parents[2] / "assets/models/nightgrid/north_slip"
bpy.ops.wm.read_factory_settings(use_empty=True)


def spectrum():
    # Seamless slope bake. Filter the FFT of real noise so conjugate symmetry
    # is preserved. The third channel is independent entrained-air breakup.
    rng = np.random.default_rng(848)
    n = 512
    x, y = np.meshgrid(*([np.fft.fftfreq(n)*n]*2))
    k = np.maximum(np.hypot(x, y), .001)

    def field(power):
        a = np.fft.ifft2(np.fft.fft2(rng.normal(size=k.shape))*power).real
        return (a-a.mean()) / a.std()

    amp = np.exp(-(5/k)**2-(k/98)**2)*(.23+.77*((x*.36+y*.93)/k)**2)/k**2
    h = field(amp)
    slopes = [(np.roll(h, -1, axis)-np.roll(h, 1, axis)) for axis in (1, 0)]
    bubbles = field(np.exp(-(4/k)**2-(k/160)**2)/k**.92)
    data = np.stack([*(s/s.std() for s in slopes), bubbles], axis=-1)
    raw = (127.5+36*data).round().clip(0, 255).astype("u1")

    def chunk(name, body):
        return struct.pack(">I", len(body))+name+body+struct.pack(">I", zlib.crc32(name+body))

    lines = b"".join(b"\x00"+row.tobytes() for row in raw)
    (out/"wind_sea.png").write_bytes(b"\x89PNG\r\n\x1a\n"+
        chunk(b"IHDR", struct.pack(">2I5B", n, n, 8, 2, 0, 0, 0))+
        chunk(b"IDAT", zlib.compress(lines, 9))+chunk(b"IEND", b""))


spectrum()


def finish(name, color, metal, rough):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    m.metallic = metal
    m.roughness = rough
    return m


iron = finish("Blued iron", (.067, .086, .096), .78, .38)
brass = finish("Marine bronze", (.48, .25, .095), .84, .29)
rubber = finish("EPDM", (.012, .016, .018), 0, .71)
grout = finish("Retaining precast", (.34, .33, .30), 0, .76)
parts = []
counts = {}


def xyz(p):
    return Vector((p[0], -p[2], p[1]))


def part(mat, radius=0):
    obj = bpy.context.object
    obj.data.materials.append(mat)
    if radius:
        bevel = obj.modifiers.new("Rolled edge", "BEVEL")
        bevel.width = radius
        bevel.segments = 3
        bpy.ops.object.modifier_apply(modifier=bevel.name)
    parts.append(obj)


def plate(p, size, mat, bevel):
    bpy.ops.mesh.primitive_cube_add(size=1, location=xyz(p))
    bpy.context.object.dimensions = tuple(abs(v) for v in xyz(size))
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    part(mat, bevel)


def tube(a, b, r, mat, sides=16):
    v = xyz(b)-xyz(a)
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=r, depth=v.length,
        location=(xyz(a)+xyz(b))*.5, rotation=v.to_track_quat("Z", "Y").to_euler())
    part(mat, min(.005, r*.12))


def pack(key):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    ob = bpy.context.object
    ob.name = key
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.uv.smart_project(island_margin=.006)
    bpy.ops.object.mode_set(mode="OBJECT")
    counts[key] = sum(len(p.vertices)-2 for p in ob.data.polygons)
    parts.clear()


# Six-metre open-joint concrete unit, damp returns, recessed rubbing band.
for i in range(3):
    plate((-.046, -1.04, (i-1)*2), (.118, 2.365, 1.987), grout, .017)
    plate((-.038, -3.395, (i-1)*2), (.096, 2.332, 1.987), grout, .014)
pack("Lining")
for low in [False, True]:
    plate((.042, -.49, 0), (.058, 1.26, .34), iron, .012)
    tube((.082, -1.05, 0), (.082, .103, 0), .102, rubber, 8 if low else 20)
    plate((-.36, .182, 0), (.204, .043, .48), iron, .01)
    for sign in (-1, 1):
        tube((-.36, .2, .102*sign), (-.36, .338, .15*sign), .039, iron)
        tube((-.36, .33, 0), (-.36, .37, .28*sign), .037, iron)
        if not low:
            for y in (-1., -.46, .057):
                tube((.066, y, .127*sign), (.09, y, .127*sign), .021, brass, 6)
            for z in (-.196, .196):
                tube((-.36+sign*.066, .198, z), (-.36+sign*.066, .22, z), .016, brass, 6)
    pack("BittsFar" if low else "Bitts")


# Return hoops, bolted feet and non-slip treads. Centres match the
# existing collision ladder, including the submerged lower rungs.
ochre = finish("Powder coat", (.92,.48,.028), .14,.48)
for sign in (-1, 1):
    z = sign*.45
    tube((.22,-2.18,z),(.22,.569,z),.043,ochre)
    tube((-.38,.164,z),(-.38,.569,z),.043,ochre)
    plate((-.38,.18,z),(.239,.042,.163),iron,.011)
    for dx in (-.079,.079):
        tube((-.38+dx,.2,z),(-.38+dx,.22,z),.018,brass,6)
    points = [(-.08+.3*cos(j*pi/12),.569+.25*sin(j*pi/12),z) for j in range(13)]
    for a,b in zip(points,points[1:]):
        tube(a,b,.043,ochre,12)
    for h in (-.24,-1.45):
        tube((.008,h,z),(.22,h,z),.033,iron)
for i in range(7):
    y = .11-.31*i
    plate((.225,y,0),(.121,.072,.91),iron,.012)
    for s in (-1,0,1):
        plate((.225+.036*s,y+.036,0),(.015,.008,.78),rubber,.003)
pack("Ladder")
# Pier luminaire, spun reflector with a discrete opal aperture.
opal = finish("Opal glass", (.82,.73,.54),0,.23)
tube((0,0,0),(0,.099,0),.194,iron,24)
tube((0,-.026,0),(0,.014,0),.166,opal,24)
pack("Lantern")

# A non-boardable service pontoon on the outside of the crane pier.
# Its frame floats on two sealed HDPE pontoons along the guide piles.
timber = finish("Oiled larch", (.244,.126,.058), 0,.71)
for side in (-1,1):
    tube((side*.71,-.055,-3.64),(side*.71,-.055,3.64),.266,rubber,24)
    plate((side*.87,.235,0),(.105,.155,7.25),iron,.018)
    plate((side*1.03,.232,0),(.102,.154,7.25),rubber,.028)
    for station in (-2.84,2.84):
        tube((side*.76,.349,station),(side*.76,.51,station),.052,iron)
        tube((side*.76,.498,station-.17),(side*.76,.498,station+.17),.034,iron)
for j in range(36):
    plate((0,.308,(j-17.5)*.2),(2.04,.081,.193),timber,.005)
pack("Pontoon")
for station in (-2.84,2.84):
    tube((1.22,-1.6,station),(1.22,1.51,station),.16,iron,24)
    tube((1.22,1.37,station),(1.22,1.52,station),.175,ochre,24)
    tube((1.22,1.49,station),(1.22,1.56,station),.18,rubber,24)
pack("Piles")

# Three swept, twisted blades around each shaft. The stations change
# pitch, chord and rake, with solid edges and a reduced tip chord.
def screw(x, y, z, radius):
    tube((x, y, z-.29), (x, y, z+.03), .034, iron)
    tube((x, y, z-.05), (x, y, z+.07), .046, brass)
    for j in range(3):
        verts, faces = [], []
        for f, chord in ((.21,.2), (.54,.32), (.86,.28), (1,.085)):
            angle = j*2*pi/3 + f*.49
            for u, w in ((-1,-1), (1,-1), (1,1), (-1,1)):
                l = chord*radius*u
                verts.append(xyz((x+radius*f*cos(angle)-l*sin(angle),
                    y+radius*f*sin(angle)+l*cos(angle), z+f*.038+l*(1.-.57*f)+w*.004)))
        for i in range(12):
            b = i+1 if i%4 != 3 else i-3
            faces.append((i,b,b+4,i+4))
        mesh = bpy.data.meshes.new("Hydrofoil")
        mesh.from_pydata(verts, [], faces+[(0,1,2,3), (15,14,13,12)])
        obj = bpy.data.objects.new("Blade", mesh)
        bpy.context.collection.objects.link(obj)
        obj.data.materials.append(brass)
        parts.append(obj)


screw(0,-.232,2.805,.132)
pack("Outboard")
for s in (-1,1):
    screw(s*.63,-.49,4.124,.211)
    tube((s*.63,-.52,4.31),(s*.63,.015,4.31),.032,iron)
    plate((s*.63,-.49,4.344),(.048,.379,.212),iron,.019)
pack("Twins")
bpy.ops.export_scene.gltf(filepath=str(out/"tidal.glb"), export_format="GLB",
    export_texcoords=True, export_normals=True, export_tangents=True)
(out/"tidal.json").write_text(json.dumps({
    "source":"tools/art/forge_slip.py","author":"Original NightGrid geometry and spectral bake",
    "blender":bpy.app.version_string, "triangles":counts,
    "sha256":{f:hashlib.sha256((out/f).read_bytes()).hexdigest()
              for f in ["tidal.glb","wind_sea.png"]}}, indent=2)+"\n", encoding="utf8")
print(counts)
