"""Blender preview only. Import the proof GLB, never open a source .blend."""
from pathlib import Path
import sys

import bpy
from mathutils import Vector

model, output = map(Path, sys.argv[sys.argv.index("--")+1:])
if model.name != "service-bracket.glb" or output.name != "blender-preview.jpg":
    raise ValueError("Expected proof model and preview destination")
bpy.ops.wm.read_factory_settings(use_empty=True)
if bpy.ops.import_scene.gltf(filepath=str(model)) != {"FINISHED"}:
    raise RuntimeError("Import failed")
scene = bpy.context.scene
scene.world = bpy.data.worlds.new("Studio")
scene.world.color = (.09, .105, .13)
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 12
scene.cycles.use_denoising = False
scene.render.resolution_x = scene.render.resolution_y = 512
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "JPEG"
scene.render.image_settings.quality = 92
scene.render.filepath = str(output)


def aim(obj):
    direction = Vector((0, -.04, 0)) - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


bpy.ops.object.camera_add(location=(.39, -.9, .44))
scene.camera = bpy.context.object
scene.camera.data.type = "ORTHO"
scene.camera.data.ortho_scale = .50
aim(scene.camera)
for pos, power, size in [((-.48, -.55, .48), 28, .68), ((.38, -.20, .10), 8, .23),
                         ((-.12, .23, .45), 22, .36)]:
    bpy.ops.object.light_add(type="AREA", location=pos)
    light = bpy.context.object
    light.data.energy = power
    light.data.size = size
    aim(light)
if bpy.ops.render.render(write_still=True) != {"FINISHED"}:
    raise RuntimeError("Blender preview failed")
