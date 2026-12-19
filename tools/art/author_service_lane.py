"""Cascadia arrival blocks. Metres, +Y up, +Z toward the lane.

Only transfer the site-specific assemblies to the runtime library. The
shared High Street source owns the shop floor, door and sign coordinates.
Run Blender 5.3 --background --factory-startup --python-exit-code 1
--python tools/art/author_service_lane.py
"""
from hashlib import sha256
from math import cos, sin, pi
import json
from pathlib import Path
import sys

import bmesh
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import author_high_street as k
from author_high_street import (BRICK, STONE, ROOF, STEEL, COPPER, GLASS,
                                LIT, CERAMIC, pipe, slab, turned, profile)

CEDAR = len(k.MATS)
k.MATS.append(k.mat("Veneer", (.52, .36, .21), .01, .79))


def casting(x, y, z, width, height, depth, bevel=.022):
    """Chamfer the exposed edges of precast sills and drip courses offline."""
    blank = bmesh.new()
    try:
        bmesh.ops.create_cube(blank, size=1.)
        bmesh.ops.scale(blank, vec=(width, height, depth), verts=list(blank.verts))
        bmesh.ops.bevel(blank, geom=list(blank.edges), offset=bevel, segments=1,
                        affect='EDGES', clamp_overlap=True)
        blank.normal_update()
        for face in blank.faces:
            verts = [(v.co.x+x, v.co.y+y, v.co.z+z) for v in face.verts]
            k.m[STONE].face(verts, face.normal)
    finally:
        blank.free()


def service_leaf(x, z, wood=False):
    """Separate jambs, threshold, mortised handle and a vision light."""
    slab(STEEL, x, .0, z, 1.22, 2.39, .16)
    slab(CEDAR if wood else ROOF, x, .065, z+.09, 1.05, 2.21, .04)
    slab(GLASS, x-.19, 1.15, z+.12, .32, .86, .034)
    slab(STEEL, x, .07, z+.112, 1.06, .21, .019)
    pipe(STEEL, (x+.4, .93, z+.108), (x+.4, .93, z+.18),
         (x+.24, .93, z+.18), r=.02)
    slab(STONE, x, -.09, z+.06, 1.28, .15, .36)
    slab(STEEL, x, 2.52, z+.1, .49, .15, .24)
    slab(LIT, x, 2.5, z+.14, .44, .04, .13)


def downpipe(x, z, height):
    """Cranked offset into an above-grade cast iron shoe."""
    pipe(STEEL, (x, .11, z), (x, height-.32, z), (x, height-.09, z-.19), r=.064)
    turned(STEEL, x, z, [(-.08, .099), (.65, .099), (.7, .11), (.76, .11)])
    for i in range(2, int(height), 3):
        pipe(STEEL, (x, i, z+.056), (x, i, z-.32), r=.074)


def works_archive(x, bay, _style):
    """Cast flywheels and line shaft pulleys retained from the old works."""
    k.vitrine(x)
    # Stagger the sectioned exhibits clear of the centre glazing bar.
    slab(BRICK, x, .665, 2.637, 2.923, 1.847, .066)
    axles = {0: [(-.58, 1.49, .69), (.86, 1.21, .38)],
             2: [(-.92, 1.19, .38), (.65, 1.57, .765)],
             3: [(-.69, 1.33, .52), (.65, 1.53, .59)]}
    for dx, y, radius in axles[bay]:
        c = x+dx
        for z in (2.759, 3.029):
            pipe(STEEL, (c-.165, .663, z), (c, y, z), (c+.165, .663, z), r=.048)
        pipe(STEEL, (c, y, 2.688), (c, y, 3.097), r=.105, n=12)
        pipe(COPPER, (c, y, 3.089), (c, y, 3.138), r=.066)
        for i in range(4):
            u = radius*cos(i*pi/4)
            v = radius*sin(i*pi/4)
            pipe(STEEL, (c-u, y-v, 2.90), (c+u, y+v, 2.90), r=.036, n=6)
        # Continuous lip and inner bore with true negative spaces.
        def section(angle):
            return [(c+r*cos(angle), y+r*sin(angle), z)
                    for r, z in ((radius, 2.833), (radius, 2.967),
                                 (radius-.092, 2.967), (radius-.092, 2.833))]
        for i in range(24):
            angle = (i+.5)*pi/12
            p = section(i*pi/12)
            q = section((i+1)*pi/12)
            for j, (radial, facing) in enumerate(((0,-1), (1,0), (0,1), (-1,0))):
                k.quad(k.m[COPPER if j==2 else STEEL], p[j-1], p[j], q[j], q[j-1],
                       (radial*cos(angle), radial*sin(angle), facing))
        slab(STEEL, c, .661, 3.092, .174, .173, .046)
        slab(CERAMIC, c, .733, 3.121, .38, .144, .022)
        for i in range(3):
            slab(ROOF, c-.024*i, .759+.038*i, 3.134, .313-.048*i, .014, .009)


def instrument(x, bay, _style):
    """Static wafer-transfer cutaway in a shallow sealed display case."""
    k.vitrine(x)
    slab(STONE, x, .675, 2.634, 2.927, 1.864, .049)
    slab(CERAMIC, x, .662, 2.93, 2.937, .177, .547)
    # Arm poses and bases face different transfer stages. All parts sit
    # behind the nearest face of the sealed glass at Z=3.2395.
    side = -1 if bay == 2 else 1
    u = x-.68*side
    v = x+.74*side
    turned(STEEL, u, 2.913, [(.833,.228), (.953,.228), (1.018,.167), (1.32,.167)])
    elbow = (x+side*(-.36 if bay == 0 else -.86), 2.106, 2.917)
    wrist = (v, 1.78 if bay == 3 else 1.51, 2.917)
    for a, b in [((u, 1.29, 2.917), elbow), (elbow, wrist)]:
        pipe(CERAMIC, a, b, r=.106, n=10)
    for a, h, z in [(u, 1.29, 2.917), elbow, wrist]:
        pipe(STEEL, (a,h,z-.134), (a,h,z+.132), r=.15, n=12)
        pipe(CERAMIC, (a,h,z+.128), (a,h,z+.163), r=.096, n=10)
        pipe(GLASS, (a,h,z+.16), (a,h,z+.176), r=.055, n=8)
    turned(STEEL, v, 2.917, [(wrist[1]-.22,.109), (wrist[1]-.166,.109), (wrist[1],.066)])
    turned(GLASS, v, 2.917, [(wrist[1]-.237,.174), (wrist[1]-.218,.174)], 16)
    turned(STEEL, v, 2.917, [(.824,.244), (1.062,.229), (1.12,.19)])
    for i in range(4):
        y = 1.12+.021*i
        turned(GLASS if i%2 else COPPER, v, 2.917, [(y,.173), (y+.021,.173)], 12)
    # Recessed status monitor carried on the instrument bulkhead.
    screen = x+1.037*side
    slab(STEEL, screen, 1.933, 2.704, .741, .461, .082)
    slab(GLASS, screen, 1.968, 2.747, .664, .389, .024)
    for i in range(4):
        slab(CERAMIC, screen-.049*i, 2.027+.083*i, 2.766, .542-.098*i, .028, .014)


def clerestory(shop):
    """A converted machine hall facing the square and its working counterpart."""
    if shop:
        k.ground_floor("Foundry", works_archive)
    else:
        k.start()
        slab(STONE, 0, -.45, 0, 13.54, .69, 8.69)
    low = 3.76 if shop else .19
    top = 10.43 if shop else 6.45
    slab(BRICK, 0, low, 0, 13.36, top-low, 8.44)
    slab(STONE, 0, low, 0, 13.57, .31, 8.79)
    for side in (-1, 1):
        z = side*4.238
        # Continuous masonry piers project beyond recessed steel sash.
        for x in (-6.45, -3.225, 0, 3.225, 6.45):
            slab(BRICK, x, low+.29, z, .47, top-low-.29, .57)
            casting(x, top-.186, z, .53, .388, .62)
        for i in range(4):
            x = (i-1.5)*3.225
            bottom = top-5.12 if shop else top-2.17
            h = top-.61-bottom
            slab(STEEL, x, bottom-.09, z, 2.69, h+.18, .131)
            casting(x, bottom-.098, z, 2.77, .145, .45)
            for j in (-1, 0, 1):
                pane = LIT if shop and i == 1 and side > 0 else GLASS
                slab(pane, x+j*.853, bottom, z+side*.072, .795, h, .032)
            for j in range(1, 5 if shop else 2):
                slab(STEEL, x, bottom+j*h/(5 if shop else 2), z+side*.105, 2.58, .057, .062)
        for axis in (-2.76, 0, 2.76):
            slab(GLASS, 6.69*side, top-2.11, axis, .08, 1.47, 2.31)
            slab(STEEL, 6.738*side, top-2.17, axis, .06, 1.56, .059)
            slab(STONE, 6.694*side, top-2.26, axis, .39, .158, 2.53)
    if not shop:
        # Two roller bays flanked by a human door and louvred plant intake.
        for x in (-1.61, 1.61):
            slab(STEEL, x, .0, 4.216, 2.74, 4.02, .196)
            for i in range(15):
                slab(GLASS if i == 8 else ROOF, x, i*.253, 4.321, 2.54, .226, .034)
            slab(STEEL, x, 3.79, 4.377, 2.68, .32, .342)
        service_leaf(-4.84, 4.252)
        for j in range(11):
            slab(STEEL, 4.83, 1.54+j*.149, 4.255, 2.158, .088, .227)
    # Two northlights. Structural ribs follow the folded plane into a
    # collector at the trough. The glazed return closes each vertical face.
    for z in (-4.36, 0.):
        profile(BRICK, [(top-.04, z), (top+2.38, z), (top-.04, z+4.36)], -6.66, 6.66)
        profile(ROOF, [(top+2.38, z-.12), (top+2.59, z-.12),
                       (top+.09, z+4.36), (top-.12, z+4.36)], -6.84, 6.84)
        slab(GLASS, 0, top+.18, z-.018, 12.71, 2.067, .058)
        for x in range(-6, 7, 2):
            slab(STEEL, x, top+.07, z-.06, .082, 2.37, .113)
            pipe(STEEL, (x, top+2.59, z-.113), (x, top+.09, z+4.36), r=.035)
        slab(STEEL, 0, top-.02, z+4.37, 13.59, .18, .28)
    downpipe(6.43, 4.646, top)
    k.finish("Exchange" if shop else "MachineHall")


def risers(top, count):
    """Roof exhaust plenum, intake blades, swaged collars and rain caps."""
    slab(STEEL, -2.41, top-.1, -.37, 6.86, 1.78, 3.48, .14)
    for side in (-1, 1):
        for i in range(8):
            slab(ROOF, -2.41, top+.24+i*.162, -.37+side*1.77, 6.42, .087, .237)
    for i in range(count):
        x = -4.55+2.17*i
        h = top+3.67+i*.34
        turned(STEEL, x, -.67, [(top+1.6, .77), (top+1.92, .77), (top+2.14, .52),
                               (h-.49, .52), (h-.41, .56), (h, .56)])
        turned(ROOF, x, -.67, [(h, .43), (h+.15, .43), (h+.23, .67), (h+.35, .26)])


def research(shop):
    """Finned research wing and window-sparse mechanical support building."""
    if shop:
        k.ground_floor("Foundry", instrument)
    else:
        k.start()
        slab(STONE, 0, -.46, 0, 13.17, .74, 8.56)
        slab(STEEL, 0, .18, 0, 13.05, 3.68, 8.36)
        service_leaf(4.63, 4.19)
        for x in (-4.65, -1.62, 1.41):
            slab(ROOF, x, .44, 4.19, 2.81, 2.98, .127)
            for i in range(13):
                slab(STEEL, x, .62+i*.207, 4.279, 2.62, .11, .128)
    floors = 4 if shop else 2
    for level in range(floors):
        y = 3.76+level*3.96
        # Top office level retreats to a roof walk. The stair core carries
        # through the parapet rather than randomly shifting the envelope.
        inset = 1.43 if level == floors-1 else 0.
        casting(0, y+.145, 0, 13.49, .29, 8.91)
        slab(STEEL, 0, y+.27, -inset*.5, 12.88, 3.69, 8.11-inset)
        for side in (-1, 1):
            z = 4.066-inset if side > 0 else -4.066
            for i in range(8):
                x = (i-3.5)*1.573
                glass = LIT if shop and (i+level*2+side) % 9 in (0, 1) else GLASS
                slab(glass if shop else STONE, x, y+.96, z, 1.493, 2.74, .09)
                slab(STEEL, x, y+3.11, z+side*.09, 1.53, .068, .109)
            for j in range(9):
                x = (j-4)*1.573
                slab(STONE, x, y+.78, z+side*.213, .138, 3.17, .54)
            slab(STEEL, 0, y+.82, z+side*.19, 12.88, .134, .53)
            for i in range(4):
                z = (i-1.5)*(1.96-inset*.25)-inset*.5
                slab(GLASS, 6.47*side, y+.98, z, .084, 2.72, 1.85-inset*.25)
                slab(STEEL, 6.53*side, y+3.11, z, .15, .068, 1.86-inset*.25)
    top = 3.76+floors*3.96
    casting(0, top+.16, -.715, 13.37, .32, 7.38)
    slab(ROOF, 0, top+.316, -.715, 13.12, .072, 7.29)
    slab(STONE, 4.66, top-4.91, -2.51, 3.54, 7.41, 3.69, .076)
    slab(STEEL, 4.66, top+2.42, -2.51, 3.67, .19, 3.81)
    for i in range(12):
        slab(STEEL, 4.66, top+.68+i*.122, -.64, 2.96, .083, .121)
    risers(top+.38, 2 if shop else 3)
    k.finish("Research" if shop else "AirPlant")


def flats(campus):
    """Three split timber maisonettes or a taller masonry residence hall."""
    k.start()
    wall = BRICK if campus else CEDAR
    slab(STONE, 0, -.46, 0, 13.36, .75, 8.084)
    levels = 5 if campus else 2
    for level in range(levels):
        y = level*3.09
        slab(wall, 0, y+.21, 0, 13.01, 2.9, 7.91)
        casting(0, y+.27, 0, 13.24, .22, 8.074)
        for side in (-1, 1):
            z = side*3.99
            for i in range(6):
                x = (i-2.5)*2.088
                if side == 1 and level == 0 and i in ((0,) if campus else (0, 2, 4)):
                    service_leaf(x, z, not campus)
                    continue
                tint = LIT if (i*3+level*7+side) % 11 in (3, 6) else GLASS
                slab(STEEL, x, y+.762, z, 1.748, 2.058, .15)
                slab(tint, x, y+.83, z+side*.081, 1.58, 1.903, .04)
                slab(STEEL, x-.34, y+.811, z+side*.13, .052, 1.953, .082)
                slab(STONE, x, y+.71, z+side*.073, 1.862, .105, .363)
            for i in range(7):
                slab(wall, (i-3)*2.088, y+.23, z, .243, 2.864, .47)
            for i in range(3):
                slab(GLASS, side*6.522, y+.91, (i-1)*2.31, .106, 1.71, 1.61)
                slab(STONE, side*6.535, y+.81, (i-1)*2.31, .334, .126, 1.76)
        if not campus and level == 1:
            for x in (-4.176, 0, 4.176):
                casting(x, y+.26, 4.266, 3.65, .17, .932)
                for d in (-1, 1):
                    pipe(STEEL, (x+d*1.71, y+.299, 4.637), (x+d*1.71, y+1.45, 4.637), r=.037)
                    pipe(STEEL, (x+d*1.71, y+1.42, 4.637), (x+d*1.71, y+1.42, 3.92), r=.033)
                for j in range(5):
                    slab(CEDAR, x, y+.44+j*.213, 4.618, 3.46, .13, .048)
    h = levels*3.09
    if campus:
        casting(0, h+.215, 0, 13.6, .27, 8.668)
        slab(ROOF, 0, h+.322, 0, 13.362, .109, 8.486)
        # Single stair lantern carried by the outer pier line.
        slab(BRICK, -4.97, h-.16, 0, 2.71, 2.52, 5.51)
        for side in (-1, 1):
            slab(GLASS, -4.97, h+.89, side*2.762, 2.32, 1.21, .061)
        slab(ROOF, -4.97, h+2.33, 0, 3.33, .23, 5.91)
    else:
        # Split ridge with high slot lighting at the break.
        profile(CEDAR, [(h+.02, -4.), (h+1.33, .45), (h+.02, 4.)], -6.51, 6.51)
        profile(ROOF, [(h, -4.47), (h+.23, -4.47), (h+1.61, .53), (h+1.38, .53)], -6.78, 6.78)
        profile(ROOF, [(h+1.94, .41), (h+2.17, .41), (h+.22, 4.669), (h, 4.669)], -6.78, 6.78)
        slab(GLASS, 0, h+1.308, .464, 13.01, .697, .077)
        for x in range(-6, 7, 2):
            slab(STEEL, x, h+1.31, .393, .069, .693, .154)
        for side in (-1, 1):
            k.m[CEDAR].face([(side*6.503, h+1.33, .45), (side*6.503, h+2.05, .45),
                             (side*6.503, h+.01, 4.39)], (side, 0, 0))
        slab(STEEL, 0, h-.07, 4.648, 13.62, .17, .133)
    downpipe(6.25, 4.38 if campus else 4.55, h+.14)
    k.finish("Residence" if campus else "Duplex")


def generate():
    k.parts.clear()
    for street in (True, False):
        clerestory(street)
        research(street)
        flats(street)
    totals = k.write_model(k.OUT, "service_lane", k.parts, k.MATS, {},
                           "NightGrid / Cascadia service lanes", binary=True)
    payload = (k.OUT/"service_lane.glb").read_bytes()
    data = {
        "author": "NightGrid Afterhours",
        "source": "tools/art/author_service_lane.py",
        "blender": bpy.app.version_string,
        "source_sha256": sha256(Path(__file__).read_text(encoding="utf8").encode()).hexdigest(),
        "geometry": "Original metre-scale High Street modules, +Y up, +Z to street or lane",
        "glb_sha256": sha256(payload).hexdigest(),
        "triangles": totals,
        "import": "Godot 4.8 generate_lods, ensure_tangents and create_shadow_meshes",
        "materials": {
            "Kiln, Slate, Gunmetal": "CC0 assets/models/nightgrid/crane_gear/SOURCE.json",
            "Plaster": "CC0 assets/pbr/synaxis_architecture/SOURCE.json white_plaster_02",
            "Oak, Veneer": "CC0 assets/pbr/synaxis_breakroom/SOURCE.json black_walnut_veneer_02",
            "other": "High Street original parametric finishes"
        }
    }
    (k.OUT/"service_lane.json").write_text(json.dumps(data, indent=2)+"\n", encoding="utf-8", newline="\n")
    print(totals, len(payload))


if __name__ == "__main__":
    generate()
