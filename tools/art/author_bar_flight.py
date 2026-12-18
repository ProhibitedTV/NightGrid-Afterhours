"""Blender --background --factory-startup --python tools/art/author_bar_flight.py -- source.glb
Run from repository root. See assets/bar/CREDITS.md for source and terms.
"""
import hashlib
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

source = Path(sys.argv[-1])
assert hashlib.sha256(source.read_bytes()).hexdigest() == "5d95e2a6e6177d96fc1f81ace0e66bf3ccfefceffaa6e8cb494d24d0e960face"
out = Path("assets/bar")
out.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(source))
bpy.context.view_layer.update()
bpy.ops.object.select_all(action="DESELECT")

# Single tiny enamel / foil / glass atlas. Each house has a distinct tide mark.
houses = [
    ("Jack_Daniel", "LowTide", .268, "47222d", "b04a46"),
    ("Pernod", "Sounding", .316, "104341", "e5c581"),
    ("Jameson", "Channel", .284, "5a311c", "427697"),
]
image = bpy.data.images.new("TideMarks", width=384, height=128, alpha=False)
pixels = []
for y in range(128):
    for i, (_, _, _, glass, paper) in enumerate(houses):
        for x in range(128):
            ink = "f2d397" if i != 1 else "133945"
            color = glass
            if 18 <= y <= 66:
                color = paper
                if y in [20, 23, 61, 64] or abs(abs(x-64)+abs(y-43)-13) < 2:
                    color = ink
                if abs(y-43) <= 4 and abs(x-64) <= 5 and (x-64+i*2) % 4 < 2 and abs(x-64) <= i*2+1:
                    color = ink
            if y > 115 or y in (96, 98, 110):
                color = ink if y < 121 else paper
            pixels.extend([(c/255)**2.2 for c in bytes.fromhex(color)] + [1])
image.pixels[:] = pixels
image.pack()
material = bpy.data.materials.new("Enamel and smoked glass")
material.use_nodes = True
tree = material.node_tree
shader = tree.nodes.get("Principled BSDF")
shader.inputs["Roughness"].default_value = .235
shader.inputs["Metallic"].default_value = .09
tex = tree.nodes.new("ShaderNodeTexImage")
tex.image = image
tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])

flight = []
for i, (prefix, name, height, _, _) in enumerate(houses):
    donor, = [obj for obj in bpy.data.objects if obj.type == "MESH" and obj.name.startswith(prefix)]
    mesh = donor.data.copy()
    mesh.name = name
    mesh.materials.clear()
    mesh.materials.append(material)
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    coords = [donor.matrix_world @ v.co for v in mesh.vertices]
    lo = Vector(min(p[k] for p in coords) for k in range(3))
    hi = Vector(max(p[k] for p in coords) for k in range(3))
    origin = Vector(((hi.x+lo.x)/2, (hi.y+lo.y)/2, lo.z))
    for v, p in zip(mesh.vertices, coords):
        q = (p-origin) * (height/(hi.z-lo.z))
        # Round off square corners and change shoulder taper and proportions.
        t = q.z/height
        if i == 0 and q.xy.length:
            q.xy *= .25 + .75*max(abs(q.x), abs(q.y))/q.xy.length
        q.x *= 1.09-.15*t
        q.y *= .98-.11*t
        v.co = q
    mesh.update()
    uv = mesh.uv_layers.new(name="Label")
    for face in mesh.polygons:
        vertices = [mesh.vertices[k].co for k in face.vertices]
        angles = [.5+math.atan2(p.x, -p.y)/math.tau for p in vertices]
        seam = max(angles)-min(angles) > .5
        for k, p, angle in zip(face.loop_indices, vertices, angles):
            if seam and angle < .5:
                angle += 1
            uv.data[k].uv = ((i+.05+.88*angle)/3, .006+.988*p.z/height)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location.x = (i-1)*.121
    obj.rotation_euler.z = (.12, -.17, .07)[i]
    obj["credit"] = "20 Liquor bottles by Yannick Deharo, adapted geometry and new labels CC BY-SA 4.0. See CREDITS.md"
    flight.append(obj)
bpy.ops.object.select_all(action="DESELECT")
for obj in flight:
    obj.select_set(True)
bpy.context.view_layer.objects.active = flight[1]
bpy.ops.object.join()
bpy.context.object.name = "TideMarks"
bpy.ops.export_scene.gltf(filepath=str(out/"tide_marks.glb"), use_selection=True, export_extras=True,
                          export_copyright="Yannick Deharo / NightGrid adaptation CC BY-SA 4.0")
