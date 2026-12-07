"""Export Quay's original fitted pivot door using Blender --background --python."""
import math
import sys
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)

def material(name, color, metallic, roughness, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, alpha)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, alpha)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Alpha"].default_value = alpha
    return m

bronze = material("Patinated blackened bronze", (.103, .072, .044), .75, .38)
brass = material("Worn satin brass", (.46, .29, .105), .82, .27)
glass = material("Smoke grey safety glass", (.11, .17, .16), 0, .15, .36)
enamel = material("Forest green vitreous enamel", (.022, .083, .059), .23, .34)

# Coordinates are Godot hinge-local X, height and depth. Blender's glTF
# exporter maps (x, -depth, height) back to those same coordinates.
def rail(m, x, h, z, width, height, depth, bevel=.007):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, -z, h))
    ob = bpy.context.object
    ob.dimensions = (width, depth, height)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.data.materials.append(m)
    if bevel:
        mod = ob.modifiers.new("Machined edge", "BEVEL")
        mod.width = bevel
        mod.segments = 3
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return ob

def pull(x, h, z, length):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=.014, depth=length,
                                      location=(x, -z, h))
    ob = bpy.context.object
    ob.data.materials.append(brass)
    for face in ob.data.polygons:
        face.use_smooth = len(face.vertices) == 4
    for dy in (-length*.34, length*.34):
        rail(brass, x, h+dy, z*.62, .032, .032, .083, .004)

left, right = -2.704, -.016
mid = (left + right) * .5
for x in (left+.041, -1.37, right-.041):
    rail(bronze, x, 1.475, 0, .082, 2.896, .108)
for h, thickness in ((.074,.094), (.605,.105), (2.885,.111), (2.33,.046)):
    rail(bronze, mid, h, 0, 2.688, thickness, .108)
for x, width in ((-2.037,1.249), (-.686,1.285)):
    rail(enamel, x, .338, 0, width, .432, .064)
    # Leave the top rail, transom and kick panels opaque; the glazing
    # itself is two seated panels, not a transparent full-size slab.
    rail(glass, x, 1.476, 0, width, 1.648, .016, 0)
    rail(glass, x, 2.593, 0, width, .508, .016, 0)
    for z in (-.036, .036):
        rail(brass, x, .652, z, width, .014, .012, .002)
for z in (-.087, .087):
    pull(-2.46, 1.13, z, .44)
    rail(bronze, -2.46, 1.13, z*.5, .083, .49, .019, .008)
for h in (.25, 1.47, 2.68):
    rail(brass, -.033, h, 0, .048, .10, .108)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.join()
ob = bpy.context.object
ob.name = "Quay Bronze Pivot Leaf"
bpy.context.scene.cursor.location = (0, 0, 0)
bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
bpy.ops.export_scene.gltf(filepath=sys.argv[sys.argv.index("--")+1],
                         export_format="GLB", use_selection=True)
