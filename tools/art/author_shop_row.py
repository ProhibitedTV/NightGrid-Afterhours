"""Morrow Bay retrofit kit. Run from the game root in Blender background mode.

Design coordinates are metres, +Y up, the street lies toward -Z. All panels
are drawn from sections; stock profiles are shared across the three scales.
"""
from pathlib import Path
from math import cos, sin, tau
import hashlib
import json

import bpy
import bmesh
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "assets/models/nightgrid/shop_row"
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
parts = {}
materials = {}
for key, color in {
    "Sash": (.09, .12, .14), "Cast": (.49, .48, .43), "Lintel": (.22, .24, .23),
    "Display": (.15, .28, .32), "Shade": (.28, .18, .09), "Lens": (1, .84, .58),
    "Spandrel": (.11, .18, .24), "Membrane": (.12, .12, .12),
    "Walnut": (.38, .22, .1), "Porcelain": (.87, .81, .73),
    "Vermilion": (.55, .05, .024),
}.items():
    material = bpy.data.materials.new(key)
    material.diffuse_color = (*color, 1)
    materials[key] = material


class Part:
    def __init__(self, name):
        self.name = name
        self.vertices, self.faces, self.slots = [], [], []

    def loft(self, key, a, b):
        # Profiles are convex, so correct both cap and rim orientation once.
        n = len(a)
        i = len(self.vertices)
        points = [Vector(v) for v in a + b]
        if (points[1]-points[0]).cross(points[2]-points[0]).dot(points[n]-points[0]) < 0:
            points = points[:n][::-1] + points[n:][::-1]
        self.vertices.extend((x, -z, y) for x, y, z in points)
        self.faces.extend([list(range(i+n-1, i-1, -1)), list(range(i+n, i+2*n))])
        for j in range(n):
            u, v = i+j, i+(j+1) % n
            self.faces.append((u, v, v+n, u+n))
        self.slots.extend([key]*(n+2))

    def rail(self, key, x0, x1, profile):
        self.loft(key, *[[(x, y, z) for y, z in profile] for x in (x0, x1)])

    def stile(self, key, x, y, z, w, h, d, bevel=0):
        a, b = x-w/2, x+w/2
        c, e = z-d/2, z+d/2
        r = min(bevel, w*.45, d*.45)
        path = [(a, c), (b, c), (b, e), (a, e)] if not r else [
            (a+r,c), (b-r,c), (b,c+r), (b,e-r), (b-r,e), (a+r,e), (a,e-r), (a,c+r)]
        self.loft(key, *[[(u, v, t) for u, t in path] for v in (y, y+h)])

    def pipe(self, key, a, b, r, n=8):
        axis = (Vector(b)-Vector(a)).normalized()
        u = axis.orthogonal().normalized()*r
        v = axis.cross(u)
        self.loft(key, *[[Vector(p) + u*cos(tau*j/n) + v*sin(tau*j/n)
                           for j in range(n)] for p in (a, b)])

    def finish(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.vertices, [], self.faces)
        assert not mesh.validate(), self.name
        keys = list(dict.fromkeys(self.slots))
        for k in keys:
            mesh.materials.append(materials[k])
        mesh.update()
        uv = mesh.uv_layers.new(name="Metric")
        pane = 0
        for face, slot in zip(mesh.polygons, self.slots):
            face.material_index = keys.index(slot)
            # Planar per hard edge; one UV repeat per 2 m of extrusion.
            n = face.normal
            u = Vector((0, 0, 1)).cross(n).normalized() if abs(n.z) < .98 else Vector((1, 0, 0))
            v = n.cross(u).normalized()
            if slot == "Spandrel":
                points = [mesh.vertices[i].co for i in face.vertices]
                left, right = min(p.dot(u) for p in points), max(p.dot(u) for p in points)
                low, high = min(p.dot(v) for p in points), max(p.dot(v) for p in points)
                pane += 1
            for loop in face.loop_indices:
                p = mesh.vertices[mesh.loops[loop].vertex_index].co
                if slot == "Spandrel":
                    # Inset the island to survive UV quantization at import.
                    uv.data[loop].uv = (pane % 11 + .02 + .96*(p.dot(u)-left)/(right-left),
                                        .02 + .96*(p.dot(v)-low)/(high-low))
                else:
                    uv.data[loop].uv = (p.dot(u)*.5, p.dot(v)*.5)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        parts[self.name] = sum(len(f.vertices)-2 for f in mesh.polygons)


def shop(name, divisions, canopy, upper=False):
    """Clear 2.80 x 3.05 hinge volume, flanking windows inside the 260 mm wall."""
    p = Part(name)
    s = p.stile
    for x, width in ([(0, 9.6)] if upper else [(-3.1, 3.4), (3.1, 3.4)]):
        sill = .81 if upper else (.62 if divisions == 4 else .41)
        a, b = x-width*.5, x+width*.5
        s("Cast", x, 0, .094, width, sill, .332)
        p.rail("Lintel", a, b, [(sill-.045,-.15), (sill+.02,-.15),
                                (sill+.06,.22), (sill-.045,.22)])
        top = 3.38 if upper else 3.1
        s("Lintel", x, top, .083, width, 4.1-top, .354)
        s("Display", x, sill+.045, .134, width-.085, top-sill-.055, .012)
        for k in range(divisions+1):
            post = a+.053+k*(width-.106)/divisions
            edge = k in (0, divisions)
            s("Sash", post, sill+.02, .09, .106 if edge else .052,
              top-sill-.015, .288 if edge else .169, .012)
            if edge:
                s("Lintel", post, sill, -.073, .084, top-sill, .062, .009)
        for y in (sill+.046, top-.075, top-.55):
            s("Sash", x, y, .084, width-.135, .059, .164, .009)
        if upper or divisions == 4:
            s("Sash", x, 1.82, .075, width-.135, .054, .154)
        if upper:
            for k in (0, 3, 5):
                h = (.78, .48, 1.43)[k % 3]
                s("Shade", a+(k+.5)*width/divisions, top-h, .202, width/divisions-.13, h, .027)
    if not upper:
        # Cast head plate and a rain canopy folded down at the drip edge.
        s("Sash", 0, 3.056, .092, 2.802, .115, .326, .018)
        # Outer face is the sign datum at -1.92 in all three kits.
        s("Sash", 0, 3.45, -1.842, 10.34, .649, .156, .034)
        for y in (3.51, 4.046):
            s("Lintel", 0, y, -1.919, 10.37, .047, .061, .012)
        p.rail("Shade" if divisions == 3 else "Sash", -5.12, 5.12,
               [(3.43,-1.85), (3.53,-1.85), (3.58,.05), (3.48,.05)])
        for j in range(-3, 4):
            x = 1.62*j
            s("Sash", x, 3.385, -canopy/2, .052, .106, canopy)
            if abs(j) >= 2:
                p.pipe("Sash", (x,4.01,-1.8), (x,4.31,-.06), .024)
                s("Lintel", x, 4.22, -.035, .114, .165, .136, .016)
        for x in (-3.16, 0., 3.16):
            s("Sash", x, 3.385, -1.15, 1.19, .081, .194, .021)
            s("Lens", x, 3.371, -1.15, 1.09, .016, .135, .009)
        if divisions == 3:
            for j in range(-15, 16):
                p.pipe("Shade", (j*.327,3.415,-canopy), (j*.327,3.491,-.12), .024, 6)
        if divisions == 4:
            for j in range(5):
                s("Lintel", 0, 3.116+j*.061, -.077, 2.79, .041, .192)
        # Recessed access reader at the fixed jamb, beyond the hinge.
        s("Sash", 1.486, 1.14, -.138, .148, .254, .071, .018)
        s("Spandrel", 1.486, 1.193, -.176, .115, .162, .009)
    p.finish()


def storey(name, bays, span, sill, head, kind, balcony=False):
    """A full 16 x 24 m envelope course. The original mass closes each reveal."""
    p = Part(name)
    s = p.stile
    # A cut sill and transom in front of the pane make a shadow pocket.
    for j in range(bays):
        x = (j+.5-bays*.5)*(15.18/bays)
        a, b = x-span*.5, x+span*.5
        s("Spandrel", x, sill, -12.035, span, head-sill, .044)
        for edge in (a, b):
            s("Sash", edge, sill-.04, -12.095, .093, head-sill+.085, .205)
        for y in (sill, head-.045, head-.51):
            s("Sash", x, y, -12.091, span, .06, .121)
        for k in range(1,kind+1):
            s("Sash", a+k*span/(kind+1), sill+.04, -12.09, .052, head-sill-.055, .094)
        p.rail("Cast", a-.147, b+.147,
               [(sill-.121,-12.31), (sill-.057,-12.31), (sill+.009,-11.99), (sill-.121,-11.99)])
        if name in ("Loft", "Mercantile", "Freight"):
            p.rail("Cast", a-.16, b+.16, [(head,-12.18),(head+.18,-12.24),
                                        (head+.18,-11.98),(head,-11.98)])
            if name == "Loft":
                s("Lintel", x, 1.47, -12.108, span, .046, .103)
        if name in ("Curtain", "Civic", "Freight"):
            s("Lintel", a-.135, 0, -12.154, .139, 3.4, .38, .024)
        if name in ("Hotel", "Mercantile", "Garden") and j % 3 != 1:
            h = .38+.17*(j % 5)
            s("Shade", x, head-h, -12.067, span-.105, h, .016)
        if balcony and j in (0, bays-1):
            p.rail("Cast", a-.26, b+.26, [(0,-13.29),(.154,-13.29),(.185,-11.97),(0,-11.97)])
            for edge in (a-.18, b+.18):
                p.pipe("Sash", (edge,.14,-13.21), (edge,1.238,-13.21), .035, 6)
                p.pipe("Sash", (edge,1.23,-13.21), (edge,1.23,-12.0), .034, 6)
                s("Lintel", edge, .23, -12.65, .042, .91, 1.12)
            for y in (.23, 1.23):
                p.pipe("Sash", (a-.18,y,-13.21), (b+.18,y,-13.21), .035, 6)
            for k in range(1, 12):
                s("Sash", a-.18+k*(span+.36)/12, .23, -13.21, .027, 1., .032)
    if name in ("Curtain", "Hotel", "Garden", "Marine"):
        p.rail("Lintel", -7.99, 7.99, [(0,-12.24),(.125,-12.36),(.178,-11.98),(0,-11.98)])
    if name in ("Curtain", "Freight"):
        for i in range(3):
            s("Sash", 0, head+.05+i*.079, -12.32, 15.64, .027, .198)
    # Lift core at the rear, service windows and party-wall returns.
    for j in (-2,-1,1,2):
        x = j*3.055
        s("Spandrel", x, 1.01, 12.043, 1.971, 1.741, .048)
        for edge in (-1.,0.,1.):
            s("Sash", x+edge, .98, 12.073, .085, 1.81, .167)
        s("Cast", x, .896, 12.088, 2.2, .124, .277)
        s("Sash", x, 2.71, 12.073, 2.056, .092, .17)
    for side in (-1, 1):
        for z in (-7.85, -2.93, 4.5, 8.32):
            s("Spandrel", side*8.04, .915, z, .045, 1.78, 2.035)
            for dz in (-1.,.23,1.):
                s("Sash", side*8.07, .88, z+dz, .176, 1.84, .071)
            s("Cast", side*8.074, .792, z, .263, .13, 2.19)
            s("Sash", side*8.074, 2.67, z, .176, .085, 2.12)
    p.finish()


def roof(name):
    p = Part(name)
    s = p.stile
    s("Membrane", 0, -.012, 0, 16, .105, 24)
    for side in (-1, 1):
        for y, h, t, key in ((.09,.47,.196,"Cast"), (.56,.076,.279,"Sash")):
            s(key, 7.901*side, y, 0, t, h, 23.603)
            s(key, 0, y, 11.897*side, 16.025, h, t)
    if name == "Monitor":
        for z in (-6, 0, 6):
            p.rail("Membrane", -5.7, 5.7,
                   [(.087,z-2.72), (1.968,z+2.067), (1.918,z+2.58), (.087,z+2.58)])
            s("Spandrel", 0, .191, z+2.599, 11.25, 1.676, .049)
            for k in range(-5,6):
                s("Sash", k*1.118, .114, z+2.634, .053, 1.814, .123)
    else:
        h = 3.35 if name == "Plant" else 2.44
        s("Cast", 1.91, .086, 4, 5.52, h, 6.43, .122)
        s("Membrane", 1.91, h+.08, 4, 5.727, .151, 6.68, .112)
        s("Sash", .18, .093, .737, 1.066, 2.14, .113)
        for j in range(10):
            p.rail("Sash", 1.62, 4.04, [(1+j*.124,.607),(1.095+j*.124,.73),
                                         (1.1+j*.124,.783),(.99+j*.124,.65)])
        for z in (-2.87, 2.99):
            s("Sash", -4.37, .068, z, 2.636, .233, 3.321, .074)
            s("Lintel", -4.37, .29, z, 2.47, 1.44, 3.13, .09)
            for j in range(8):
                s("Sash", -5.606, .521+j*.136, z, .117, .062, 2.687)
            for y,r in ((1.73,.94),(1.91,.83)):
                p.pipe("Sash" if y<1.9 else "Membrane", (-4.37,y,z),(-4.37,y+.185,z),r,20)
            for j in range(-3,4):
                s("Sash",-4.37+j*.207,2.087,z,.025,.031,1.612-abs(j)*.154)
        if name == "Plant":
            for i in range(4):
                x = -1.41+2.074*i
                p.rail("Spandrel", x, x+1.97, [(.21,-8.87),(1.2,-3.6),(1.14,-3.6),(.15,-8.87)])
                for z, height in [(-8.53,.137),(-3.87,1.019)]:
                    s("Sash", x+.984, .083, z, 1.842, height, .098)
    p.finish()


def runoff():
    p = Part("Leader")
    p.pipe("Sash", (0,0,-.109),(0,3.4,-.109),.071,10)
    p.pipe("Lintel", (0,.17,-.109),(0,.309,-.109),.082,10)
    p.pipe("Sash", (0,.256,0),(0,.256,-.113),.054)
    p.finish()


def espresso():
    """Helix west service bay. Fit inside the existing worktop projection."""
    p = Part("Espresso")
    s = p.stile
    # Suspended double-sided locator with a shaded underside. The label and
    # order interaction live on the existing counter, centered at x=-3.55.
    for x in (-4.54, -2.56):
        p.pipe("Sash", (x, 2.515, 2.81), (x, 3.92, 2.81), .017)
        p.pipe("Sash", (x, 3.87, 2.81), (x, 3.924, 2.81), .069)
    s("Sash", -3.55, 2.122, 2.813, 2.447, .405, .102, .041)
    s("Lens", -3.55, 2.111, 2.813, 2.176, .018, .074)
    for i in range(19):
        z = 1.43+.154*i
        s("Walnut", -4.719, .106, z, .098, 3.51, .123, .012)
    s("Sash", -4.68, 0., 2.8, .15, .119, 3.03, .027)
    # Shelves clear the 1.12 m counter and all of the coffee apparatus.
    for row in range(2):
        y = 1.96+row*.51
        s("Walnut", -4.565, y, 2.8, .35, .065, 2.84, .019)
        for k in (-1, 1):
            p.pipe("Sash", (-4.688,y-.23,2.8+k*1.21), (-4.43,y,2.8+k*1.21), .019)
        for k in range(-6,7):
            z = 2.8+.194*k
            height = .226+.034*((k+row)%4)
            if (k+row)%4 == 2:
                continue
            p.pipe("Porcelain" if not row else "Sash", (-4.53,y+.063,z),
                   (-4.53,y+height,z),.074,12)
            p.pipe("Walnut", (-4.53,y+height,z), (-4.53,y+height+.029,z),.077,12)
    for i in range(9):
        s("Walnut", -3.29, 3.79, 1.37+i*.356, 2.965, .144, .104, .02)
    for x in (-4.05, -2.67):
        s("Lens", x, 3.764, 2.8, .047, .033, 2.98)
    p.finish()


def rescue():
    # Cabinets flanking Eastside's threshold, with recessed backs.
    p = Part("Rescue")
    for hand in (-1, 1):
        x = 5.914*hand
        p.stile("Vermilion", x, .56, -.053, 1.198, 1.813, .124, .038)
        p.stile("Sash", x, .711, -.112, 1.079, 1.316, .032, .012)
        p.stile("Porcelain", x, 2.11, -.116, .884, .123, .017)
        for side in (-1,1):
            p.stile("Lintel", x+side*.568, .845, -.129, .043, .88, .05)
        if hand < 0:
            for radius,z,slot in ((.443,-.135,"Vermilion"),(.363,-.15,"Porcelain"),
                                  (.311,-.165,"Vermilion"),(.132,-.18,"Sash")):
                p.pipe(slot,(x,1.395,z),(x,1.395,z-.016),radius,24)
            p.pipe("Lintel",(x+.335,.792,-.142),(x+.421,1.41,-.142),.032)
        else:
            for dx in (-.253,.253):
                p.pipe("Vermilion",(x+dx,.775,-.092),(x+dx,1.642,-.092),.145,16)
                p.pipe("Porcelain",(x+dx,1.106,-.094),(x+dx,1.348,-.094),.15,16)
                p.pipe("Lintel",(x+dx,1.64,-.112),(x+dx,1.788,-.112),.054)
                p.pipe("Vermilion",(x+dx-.065,1.789,-.143),(x+dx+.196,1.789,-.143),.03)
        p.stile("Display",x,.74,-.257,1.021,1.256,.01)
    p.finish()


if __name__ == '__main__':
    shop("Steel",4,1.51)
    shop("Gallery",2,1.83)
    shop("Textile",3,1.67)
    shop("Clerestory",6,0,True)
    storey("Loft", 4, 2.63, .79, 2.78, 2)
    storey("Mercantile", 5, 2., .74, 2.83, 1)
    storey("Curtain", 5, 2.764, .3, 3.045, 2)
    storey("Hotel", 6, 1.844, .45, 2.91, 1)
    storey("Marine", 4, 2.97, .16, 2.86, 2, True)
    storey("Garden", 3, 3.52, .16, 2.71, 2, True)
    storey("Freight", 3, 4.3, 1.36, 2.87, 4)
    storey("Civic", 5, 2.376, 1.04, 2.76, 1)
    for name in ("Monitor","Plant","Stair"):
        roof(name)
    runoff()
    espresso()
    rescue()
    target = OUT / "row.glb"
    bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB", export_yup=True,
                              export_animations=False, export_tangents=True)
    (OUT / "source.json").write_text(json.dumps({
        "author": "NightGrid Afterhours", "units": "metres", "blender": bpy.app.version_string,
        "source": "tools/art/author_shop_row.py",
        "sha256": hashlib.sha256(target.read_bytes()).hexdigest(), "triangles": parts,
        "runtime": "scripts/shop_row.gd",
        "scans": ["assets/models/nightgrid/crane_gear/SOURCE.json",
                  "assets/models/nightgrid/central_exchange_curb/SOURCE.json",
                  "assets/pbr/polyhaven/SOURCE.json", "assets/pbr/synaxis_breakroom/SOURCE.json"]
    }, indent=2)+"\n", encoding="utf-8")
    print("SHOP ROW", parts)
