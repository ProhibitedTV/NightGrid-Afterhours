"""Blender 5.3. Thin mineral render and returned enamel signs for three alleys."""
import sys
from math import ceil, cos, exp, sin, sqrt, tau
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from passage_bake import emitters, hemisphere

root = Path(__file__).resolve().parents[2] / 'assets/models/nightgrid/shop_row'
# SideMass survey, canopy footprint and sign anchor (in game metres).
sites = {
    "Supper": ((-2.90, 3.25, -11, -4, -1), -10.74, -1),
    "Matinee": ((-2.50, 2.25, -5, 0, 1), -5.54, 1),
    "Tide": ((-3.05, 2.40, -12, -6, -1), -9.55, 1),
}
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(root / 'passages.glb'))
mat = bpy.data.materials.new("Lining")
rays = list(hemisphere(32))


def fabricate(name, index, args, sign_z, sign):
    source = bpy.data.objects[name]
    mesh = source.data
    solid = [tuple(p.vertices) for p in mesh.polygons
             if mesh.materials[p.material_index].name != "Display"]
    tree = BVHTree.FromPolygons([source.matrix_world @ v.co for v in mesh.vertices], solid)
    lamps = list(emitters(name, *args))
    vertices, colors, uvs, faces = [], [], [], []

    def vertex(u, h, depth, uv):
        # Local u increases to the right when looking squarely at either wall.
        at = Vector((wall+side*depth, side*u, h))
        origin = at+Vector((side*.002, 0, 0))
        blocked = 0.
        for ray in probes:
            hit = tree.ray_cast(origin, ray, .84)[3]
            if hit is not None:
                blocked += 1.-hit/.84
            elif ray.z < 0:
                blocked += max(0., 1.-(h-.15)/(-ray.z*.84))
        ambient = 1.-.81*blocked/len(probes)
        if depth < .005 and side == sign:
            # Contact behind the folded return; keep the print and fixing heads clean.
            edge = max(abs(u+side*sign_z)-.42, abs(h-1.65)-.63, 0.)
            ambient *= 1.-.6*exp(-edge*19)
        if side == -args[-1] and h < 2.71:
            # Rain leaches oxide from the pair of steel condenser seats.
            fall = 2.71-h
            across = abs(at.y-8.28)-.45
            ambient *= 1.-.42*exp(-fall*1.55-(across/(.092+.05*fall))**2)
        light = 0.
        for lamp, energy in lamps:
            path = lamp-origin
            if path.length_squared > 52:
                continue
            # The last 15 cm are within the modeled paper or glass diffuser.
            incident = energy*abs(path.x)/path.length**3
            clear = tree.ray_cast(origin, path.normalized(), path.length-.15)[0] is None
            light += incident*(1. if clear else .085*ambient)
        roof = tree.ray_cast(origin, Vector((.13*side, 0, 1)).normalized(), 6.)[0]
        colors.append((ambient, sqrt(min(1., light)), float(roof is None), 1.))
        vertices.append(at)
        uvs.append(uv)
        return len(vertices)-1

    def sheet(u0, u1, bottom, top, depth, print_face=False):
        nx, ny = ceil((u1-u0)/.15), ceil((top-bottom)/.15)
        rows = []
        for j in range(ny+1):
            row = []
            for i in range(nx+1):
                a, b = i/nx, j/ny
                uv = ((index+.006+.988*a)/3, .006+.988*b) if print_face else (2+a, b)
                v = vertex(u0+(u1-u0)*a, bottom+(top-bottom)*b, depth, uv)
                if i and j:
                    faces.append((rows[-1][i-1], rows[-1][i], v, row[-1]))
                row.append(v)
            rows.append(row)
        return rows[0]+[r[-1] for r in rows[1:]]+rows[-1][-2::-1]+[r[0] for r in rows[-2:0:-1]]

    for side, wall in [(1, args[0]), (-1, args[1])]:
        if name == "Tide" and side < 0:
            continue  # Retain the original exposed maritime brick.
        probes = [Vector((side*r.z, r.x, r.y)) for r in rays]
        sheet(*sorted((14.84*side, -5.84*side)), .155, 3.67, .0036)
        if sign != side:
            continue
        u = -sign_z*side
        rim = sheet(u-.42, u+.42, 1.02, 2.28, .035, True)
        for a, b in zip(rim, rim[1:]+rim[:1]):
            start = len(vertices)
            for k, d, uv in [(a,.003,(2,0)), (b,.003,(3,0)), (b,.035,(3,1)), (a,.035,(2,1))]:
                vertex(vertices[k].y*side, vertices[k].z, d, (uv[0]+2, uv[1]))
            faces.append(tuple(range(start, start+4)))
        # Spun stainless washers and four shallow button heads inside the keyline.
        for du in (-.369, .369):
            for h in (1.074, 2.226):
                previous = []
                for depth, radius in ((.034,.015), (.037,.015), (.038,.010), (.043,.007)):
                    ring = []
                    for k in range(10):
                        a = cos(tau*k/10)
                        b = sin(tau*k/10)
                        texel = radius*24+(.043-depth)*4
                        ring.append(vertex(u+du+radius*a, h+radius*b, depth, (4.5+texel*a, .5+texel*b)))
                    if previous:
                        for k in range(10):
                            faces.append((previous[k-1], previous[k], ring[k], ring[k-1]))
                    previous = ring
                for k in range(1, len(previous)-1):
                    faces.append((previous[0], previous[k], previous[k+1]))
    output = bpy.data.meshes.new(name+"Lining")
    output.from_pydata(vertices, [], faces)
    output.materials.append(mat)
    output.update()
    uv = output.uv_layers.new()
    tint = output.color_attributes.new(name='Light', type='BYTE_COLOR', domain='POINT')
    for loop in output.loops:
        uv.data[loop.index].uv = uvs[loop.vertex_index]
    for i, color in enumerate(colors):
        tint.data[i].color = color
    item = bpy.data.objects.new(name+"Lining", output)
    bpy.context.collection.objects.link(item)
    print(name, len(vertices), len(faces)*2, flush=True)
    return item


items = [fabricate(name, i, *site) for i, (name, site) in enumerate(sites.items())]
bpy.ops.object.select_all(action='DESELECT')
for item in items:
    item.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(root/'passage_lining.glb'), use_selection=True,
                          export_format="GLB", export_yup=True, export_animations=False,
                          export_tangents=True, export_vertex_color="ACTIVE",
                          export_all_vertex_colors=True)
