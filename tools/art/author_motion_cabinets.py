"""Blender 5.3, scene units in metres. Export reusable hardware, no lighting."""
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "assets/models/nightgrid/motion_print"
OUT.mkdir(exist_ok=True, parents=True)


def author(model):
    roof = model == "roof"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body = bmesh.new()
    # Author in cabinet elevation. +Z here will face the audience in Godot.
    def rail(a, b, width, depth, radius=0.0):
        a, b = Vector(a), Vector(b)
        along = (b-a).normalized()
        offset = along.cross(Vector((0, 0, 1)) if abs(along.z) < .99 else Vector((0, 1, 0))).normalized()
        cross = along.cross(offset)
        piece = bmesh.new()
        for v in bmesh.ops.create_cube(piece, size=1)["verts"]:
            t, s, u = v.co
            v.co = a.lerp(b, t+.5) + offset*s*width + cross*u*depth
        if radius:
            piece.normal_update()
            bmesh.ops.bevel(piece, geom=list(piece.edges), offset=radius, segments=2, affect='EDGES')
        mapping = {v: body.verts.new((v.co.x, -v.co.z, v.co.y)) for v in piece.verts}
        for f in piece.faces:
            body.faces.new([mapping[v] for v in f.verts])
        piece.free()

    def beam(x, y, z, length, h, d, r=0.0):
        rail((x-length/2, y, z), (x+length/2, y, z), h, d, r)

    w, h, y, z = (11.6, 5.8, 4.1, 0.) if roof else (4., 8., 0., .49)
    if model == "concourse":
        w, h, y, z = 7.2, 3.6, 0., 0.
    lift = 1.35 if roof else 0.
    y += lift
    bottom, top = y-h/2, y+h/2
    # Folded weather returns, hood, drip edge, tile recess and end caps.
    beam(0, y, z-.141, w+.13, h+.13, .244, .035)
    for side in (-1, 1):
        beam(side*(w/2+.05), y, z, .105, h+.13, .125, .012)
        beam(0, y+side*(h/2+.05), z, w+.18, .102, .137, .011)
        beam(side*(w/2+.082), y, z-.145, .037, h+.06, .24, .01)
    beam(0, top+.117, z-.056, w+.34, .045, .56, .01)
    beam(0, top+.085, z+.211, w+.34, .06, .025, .006)
    beam(0, bottom-.117, z, w+.21, .039, .23, .008)
    for i in range(int(w/.29)):
        beam(-w/2+.16+i*.29, bottom-.14, z, .217, .022, .11)
    if roof:
        # Cross-braced feet set back behind the parapet, service raceways,
        # back covers and locked isolator boxes visible from upper streets.
        for x in [-5.1, -2.55, 0, 2.55, 5.1]:
            for a in [-.43, -2.31]:
                beam(x, .016, a, .55, .088, .49, .015)
                beam(x, .123, a, .322, .16, .31)
            beam(x, .26, -1.37, .168, .176, 2.28)
            beam(x, 3.53+lift/2, -.43, .154, 6.64+lift, .19)
            rail((x,.29,-2.31), (x,5.95+lift,-.43), .107,.111)
            rail((x,2.44,-.46), (x,1.58,-1.964), .085,.085)
            for yy in [1.58, 4.12, 6.61]:
                beam(x, yy+lift, -.34, .29, .331, .16)
        for i in range(4):
            x = -5.1+i*2.55
            rail((x,1.58+lift,-.546), (x+2.55,4.12+lift,-.546), .077,.066)
            rail((x,6.61+lift,-.546), (x+2.55,4.12+lift,-.546), .077,.066)
        for yy in [1.58,4.12,6.61]:
            beam(0, yy+lift, -.319, w, .104,.102)
        for i in range(12):
            x = (i-5.5)*.942
            beam(x, 4.1+lift, -.27, .918, 5.7, .021)
            for k in range(7):
                beam(x, 5.34+lift+k*.077, -.306, .64, .039, .057)
        for x in [-4.2, 4.2]:
            beam(x, 2.29+lift, -.456, .712, 1.08,.373,.046)
            beam(x, 2.29+lift, -.661, .62, .98,.051)
            beam(x+.217,2.29+lift,-.715,.042,.236,.103)
            rail((x,1.85+lift,-.455),(x,.1,-.455),.064,.058)
    elif model == "concourse":
        # Deck underside at 11.86 m. Four saddles straddle the crossbeam.
        for x in (-3.18, -1.15, 1.15, 3.18):
            beam(x, 2.02, -.85, .43, .10, 1.21, .016)
            beam(x, .15, -.38, .133, 3.75, .192)
            rail((x,1.99,-1.33), (x,-1.44,-.38), .086, .114)
            for y1 in [-1.42,.4,1.68]:
                beam(x, y1, -.27, .253, .268, .13)
        for y1 in [-1.42,.4,1.68]:
            beam(0, y1, -.34, 7.1,.105,.105)
    else:
        for x in [-1.64, 0, 1.64]:
            beam(x, 0, .17, .136, 7.94, .104)
            for yy in [-3.75,-1.34,1.34,3.75]:
                beam(x, yy, .012, .35, .39, .069, .014)
                beam(x, yy, .13, .175, .135, .234)
                rail((x,yy-.17,.033), (x,yy,.2), .085,.065)
        beam(-1.42, -1.29, .145, .065, 5.76, .062)
        beam(-1.42, -3.98, .09, .065, .07, .18)
    body.normal_update()
    mesh = bpy.data.meshes.new("FoldedSteel")
    body.to_mesh(mesh)
    body.free()
    mesh.update()
    uv = mesh.uv_layers.new()
    for face in mesh.polygons:
        axis = max(range(3), key=lambda k: abs(face.normal[k]))
        for i in face.loop_indices:
            p = mesh.vertices[mesh.loops[i].vertex_index].co
            uv.data[i].uv = (p.y if axis == 0 else p.x, p.y if axis == 2 else p.z)
    # Single front face, UV(0,0) at top left after glTF conversion.
    panel = bpy.data.meshes.new("Phosphor")
    panel.from_pydata([(x,-z,yy) for x,yy in [(-w/2,bottom),(w/2,bottom),(w/2,top),(-w/2,top)]], [], [(0,1,2,3)])
    tex = panel.uv_layers.new()
    for i, pt in enumerate(((0,0),(1,0),(1,1),(0,1))):
        tex.data[i].uv = pt
    for source in [mesh, panel]:
        obj = bpy.data.objects.new(source.name, source)
        bpy.context.collection.objects.link(obj)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(model+".glb")),
        export_format="GLB", export_materials="NONE", export_texcoords=True, export_normals=True)
    print("CABINET", model, len(mesh.loop_triangles)+2)


for model in ("roof","pier","concourse"):
    author(model)
