"""Offline receiver bake for the surveyed shop passages in Blender coordinates.

R: short range sky visibility, G: cosine-weighted pendant/strip irradiance
(square-root encoded), B: relative retention at joints and outfalls.
No exposure curve, sky or rain is baked into the photographic base colour.
"""
from math import cos, sin, tau, sqrt, exp
from struct import pack
from zlib import crc32, compress
from mathutils import Vector
from mathutils.bvhtree import BVHTree

WIDTH, HEIGHT = 128, 400
# Use R/B as two bits for the finish and G for precomputed occlusion.
METALS = {"Sash": (0, 0), "Lintel": (1, 0), "Patina": (0, 1), "Shade": (1, 1)}


def hemisphere(count):
    for i in range(count):
        r = sqrt((i+.5)/count)
        yield Vector((r*cos(i*2.399963), r*sin(i*2.399963), sqrt(1-r*r)))


def geometry(mesh, metal):
    # Clear display panes do not occlude the cabinet behind them.
    solids = [tuple(f.vertices) for f in mesh.polygons if mesh.materials[f.material_index].name != "Display"]
    accel = BVHTree.FromPolygons([v.co for v in mesh.vertices], solids, all_triangles=True)
    colors = mesh.color_attributes.new(name="Finish", type="BYTE_COLOR", domain="CORNER")
    rays = list(hemisphere(8))
    slots = [m.name for m in mesh.materials]
    mesh.materials.append(metal)
    target = len(slots)
    for face in mesh.polygons:
        slot = slots[face.material_index]
        if slot not in METALS:
            for loop in face.loop_indices:
                colors.data[loop].color = (1, 1, 1, 1)
            continue
        a, b = METALS[slot]
        face.material_index = target
        normal = face.normal
        rotation = Vector((0,0,1)).rotation_difference(normal)
        dirs = [rotation @ v for v in rays]
        center = face.center
        for loop in face.loop_indices:
            point = mesh.vertices[mesh.loops[loop].vertex_index].co.lerp(center, .06)+.004*normal
            hits = sum(accel.ray_cast(point, d, .17)[0] is not None for d in dirs)
            colors.data[loop].color = (a, 1-.68*hits/len(rays), b, 1)
    return accel


def emitters(name, left, right, start, end, sign):
    x = left if sign==1 else right
    if name in ("Supper","Matinee"):
        reach = 2.48 if name=="Supper" else 1.53
        for i in range(end-start):
            yield Vector((x+sign*reach, -(start+i+.5), 2.27+.07*(i%2))), .73
    else:
        for i in range(5):
            yield Vector((x+sign*.89, -(start+end)*.5+(i-2)*.35, 3.01)), .43


def receiver(name, args, accel):
    left,right,start,end,sign = args
    sources = list(emitters(name,*args))
    rays = list(hemisphere(24))
    rows = []
    for j in range(HEIGHT):
        z = (j+.5)*.05-14
        row = bytearray()
        for i in range(WIDTH):
            x = (i+.5)*.05-3.2
            origin = Vector((x,-z,.17))
            block = 0.
            for ray in rays:
                wall = ((right if ray.x>0 else left)-x)/ray.x if ray.x else 5.
                distance = accel.ray_cast(origin, ray, 1.35)[3]
                nearest = min(wall, 1.35 if distance is None else distance)
                block += max(0.,1-nearest/1.35)
            direct = 0.
            for point, energy in sources:
                path = point-origin
                if path.length_squared>38:
                    continue
                if accel.ray_cast(origin,path.normalized(),path.length-.025)[0] is None:
                    direct += energy * path.z / path.length**3
            # Low points along the drain strips and a few settled panel ends.
            edge = min(x-left,right-x)
            joint = (z+13.9+.9)%1.8-.9
            pocket = .5+.24*cos(z*1.83+x)+.19*sin(x*4.4-z*2.45)
            hold = .1+.38*pocket+.14*exp(-30*joint**2)
            hold += .41*exp(-3*(edge-.56)**2)
            for u,v in ((left if sign==1 else right,2.27),(right if sign==1 else left,-11.65)):
                hold += .4*exp(-((x-u)**2+(z-v)**2)*1.6)
            for channel in (1-block/len(rays),sqrt(direct),hold):
                row.append(round(min(1.,max(0.,channel))*255))
        rows.append(bytes(row))
    return rows


def save_atlas(path, receivers):
    # Four horizontal strips with private UV bounds, no colour transformation.
    def block(kind, payload):
        return pack(">I",len(payload))+kind+payload+pack(">I",crc32(kind+payload))
    header = pack(">2I5B", WIDTH*len(receivers), HEIGHT, 8, 2, 0, 0, 0)
    raw = b"".join(b"\0"+b"".join(rows[j] for rows in receivers) for j in range(HEIGHT))
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+block(b"IHDR",header)+block(b"IDAT",compress(raw,9))+block(b"IEND",b""))
