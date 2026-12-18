"""Offline checks of the imported rear fittings. Cycles CPU, no game shaders."""
import bpy
import sys
from pathlib import Path
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
POOL = ROOT/"assets/models/nightgrid/motor_pool"
OUTPUT = ROOT/"qa-output/campaign/review"
OUTPUT.mkdir(parents=True,exist_ok=True)
model = sys.argv[-1]
half = {"tor_t4":2.691,"kite_rs":1.93,"relay_c8":2.756,"regent_lx":2.54}[model]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.render.engine="CYCLES"
scene.cycles.device="CPU"
scene.cycles.samples=6
scene.cycles.max_bounces=3
scene.cycles.use_denoising=True
scene.cycles.denoising_use_gpu=False
scene.render.resolution_percentage=100
scene.render.resolution_x=1104
scene.render.resolution_y=690
scene.render.threads_mode="FIXED"
scene.render.threads=4
scene.world=bpy.data.worlds.new("Studio")
scene.world.use_nodes=True
scene.world.node_tree.nodes.get("Background").inputs[0].default_value=(.36,.4,.49,1)
def asset(file,only=None):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.import_scene.gltf(filepath=str(POOL/file))
    items=list(bpy.context.selected_objects)
    for obj in items:
        if only and obj.type=="MESH" and obj.name.split(".")[0]!=only:
            obj.hide_render=True
    return items
# Optional reference bodies are the unchanged 03 assets checked out
# separately under review/before. Never overwrite the source model.
old=OUTPUT/"before"/(model+".glb")
before=asset(old) if old.exists() else []
body=asset(model+".glb")
station=asset(POOL.parent/"driver"/(model+".glb"))
for piece in station:
    if piece.name.startswith("Blade"):
        piece.hide_render=True
asset("finish.glb",model)
hardware=asset("rear_hardware.glb",model)
extra=[o for o in hardware if o.type=="MESH" and o.name.split(".")[0]==model]
assert len(extra)==1
rims=asset("wheel_sets.glb")
for rim in rims:
    rim.hide_render=True
style="Commercial" if model=="relay_c8" else "Rally"
rim=next(o for o in rims if o.name==style)
for obj in body:
    if obj.name.split(".")[0] in {"WheelFL","WheelFR","WheelRL","WheelRR"}:
        wheel=bpy.data.objects.new("Mounted",rim.data)
        scene.collection.objects.link(wheel)
        wheel.location=obj.matrix_world.translation
        ratio=wheel.location.z/.359
        wheel.scale=(.89,ratio,ratio)
for mat in bpy.data.materials:
    if not mat.node_tree:
        continue
    shader=mat.node_tree.nodes.get("Principled BSDF")
    if shader is None:
        continue
    tag=mat.name.split(".")[0]
    if tag=="Registration":
        tex=mat.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image=bpy.data.images.load(str(POOL/"registrations.png"))
        mat.node_tree.links.new(tex.outputs["Color"],shader.inputs["Base Color"])
    if tag=="Paint":
        shader.inputs["Base Color"].default_value=(.19,.219,.259,1)
    if tag in ("Taillamp","StopRail"):
        shader.inputs["Emission Color"].default_value=(1,.012,.004,1)
        shader.inputs["Emission Strength"].default_value=2.7
bpy.ops.mesh.primitive_plane_add(size=80)
floor=bpy.context.object
floor.data.materials.append(bpy.data.materials.new("Floor"))
floor.data.materials[0].diffuse_color=(.095,.103,.115,1)
aim=Vector((0,-half+.22,.67))
def point(obj):
    obj.rotation_euler=(aim-obj.location).to_track_quat("-Z","Y").to_euler()
for loc,power,width in [((-3,-4,5),380,4),((3,0,4),700,4),((.7,-6,2),180,2)]:
    bpy.ops.object.light_add(type="AREA",location=loc)
    light=bpy.context.object
    light.data.energy=power
    light.data.shape="RECTANGLE"
    light.data.size=width
    light.data.size_y=.89
    point(light)
bpy.ops.object.camera_add(location=aim+Vector((-1.36,-3.92,.56)))
scene.camera=bpy.context.object
scene.camera.data.lens=57
point(scene.camera)
for enabled in (False,True):
    if not enabled and not before:
        continue
    for part in body:
        if part.type=="MESH":
            part.hide_render=not enabled
    for part in before:
        if part.type=="MESH":
            part.hide_render=enabled
    extra[0].hide_render=not enabled
    scene.render.filepath=str(OUTPUT/(model+("-revised" if enabled else "-base")+".png"))
    bpy.ops.render.render(write_still=True)
