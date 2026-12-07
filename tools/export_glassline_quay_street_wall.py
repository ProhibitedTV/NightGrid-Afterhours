"""Author the site-specific Quay masonry wings and service bay in Blender."""
import sys
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)

def material(name, c, roughness, metallic=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*c,1)
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = roughness
    return m

brick = material("Weathered brick surface", (.38,.20,.14), .87)
stone = material("Honed sandstone", (.40,.32,.24), .77)
bronze = material("Dark aged bronze", (.11,.073,.042), .54, .39)
shade = material("Deep vent recess", (.018,.027,.024), .9)
moss = material("Green service enamel", (.038,.094,.068), .42, .24)
groups = {"Masonry": [], "Fittings": []}

def piece(mat, x0, x1, y0, y1, z0, z1, bevel=.006):
    bpy.ops.mesh.primitive_cube_add(size=1,
        location=((x0+x1)/2,-(z0+z1)/2,(y0+y1)/2))
    obj=bpy.context.object
    obj.dimensions=(x1-x0,z1-z0,y1-y0)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    obj.data.materials.append(mat)
    if bevel:
        mod=obj.modifiers.new("Tool softened edges","BEVEL")
        mod.width=bevel
        mod.segments=2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    groups["Masonry" if mat==brick else "Fittings"].append(obj)

# Split the modeled wall around the real inward-swinging entry and a service
# recess. The recess is shallow and decorative; it is not a second entrance.
service_lo,service_hi=-6.72,-5.02
left,right=-7.76,7.76
def wall(x0,x1,y0=.30,y1=3.87):
    piece(brick,x0,x1,y0,y1,-.122,.015)
wall(left,service_lo)
wall(service_hi,-1.515)
wall(service_lo,service_hi,2.78)
wall(3.91,right)
piece(brick,1.515,3.91,3.02,3.55,-.047,.016)
piece(brick,left,right,3.87,4.18,-.122,.015)
# Courser/drip profiles are distinct material changes, not façade-wide emissive stripes.
piece(stone,left,right,4.155,4.235,-.216,.008,.015)
piece(stone,left,right,3.81,3.89,-.158,.012,.010)
for a,b in [(left,service_lo),(service_hi,-1.515),(3.91,right)]:
    n=round((b-a)/1.12)
    for i in range(n):
        f=a+(b-a)*i/n
        g=a+(b-a)*(i+1)/n
        piece(stone,f+.003,g-.003,.021,.312,-.169,.011,.009)
piece(shade,service_lo,service_hi,.093,2.78,-.058,.019)
piece(moss,service_lo+.108,service_hi-.108,.115,2.52,-.096,-.040,.010)
piece(stone,service_lo-.075,service_hi+.075,2.63,2.79,-.179,.010,.015)
for x in [service_lo+.062,service_hi-.062]:
    piece(stone,x-.052,x+.052,.04,2.64,-.162,.010)
piece(bronze,service_hi-.31,service_hi-.254,1.05,1.29,-.139,-.087,.012)
for x in [service_lo+.17,service_hi-.17]:
    for y in (.35,1.23,2.21):
        piece(bronze,x-.035,x+.035,y-.052,y+.052,-.114,-.08)
piece(shade,4.86,6.33,.63,1.16,-.149,-.097,.01)
for i in range(7):
    y=.673+i*.067
    piece(bronze,4.88,6.31,y,y+.023,-.164,-.136,.003)
for x in [4.88,6.31]:
    piece(bronze,x-.018,x+.018,.64,1.15,-.172,-.125,.004)

for name, objs in groups.items():
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs: obj.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    bpy.ops.object.join()
    bpy.context.object.name=name
    bpy.context.scene.cursor.location=(0,0,0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=sys.argv[sys.argv.index("--")+1],
    export_format="GLB",use_selection=True)
