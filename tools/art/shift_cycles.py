"""Blender Cycles reference from the actual campaign surface buffers. No game dependency."""
import json
import math
from pathlib import Path
import sys
import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
folder, dest = map(Path,sys.argv[sys.argv.index("--")+1:][:2])
data = json.loads((folder/'survey.json').read_bytes())
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.samples = 12
sc.cycles.max_bounces = 5
sc.cycles.use_denoising = True
sc.render.resolution_percentage = 100
sc.render.resolution_x, sc.render.resolution_y = 1024,576
sc.render.image_settings.file_format = 'JPEG'
sc.render.image_settings.quality = 95
sc.view_settings.view_transform = "AgX"
sc.view_settings.exposure = 2.15
try:
    opts = bpy.context.preferences.addons["cycles"].preferences
    opts.compute_device_type = "OPTIX"
    opts.refresh_devices()
    for gpu in opts.devices:
        gpu.use = gpu.type == "OPTIX" and "3060" in gpu.name
        if gpu.use:
            sc.cycles.device = 'GPU'
            print("Cycles",gpu.name)
except (TypeError, RuntimeError):
    pass

def vec(p):
    return Vector((p[0],-p[2],p[1]))

sc.world = bpy.data.worlds.new("Blue hour sky")
sc.world.use_nodes = True
bg = sc.world.node_tree.nodes.get("Background")
bg.inputs['Color'].default_value = (.115,.18,.31,1)
bg.inputs['Strength'].default_value = .63
mats = {}

def material(color,r,m,image,normal,emit,concrete):
    k = str([color,r,m,image,normal,emit,concrete])
    if k in mats: return mats[k]
    mat = bpy.data.materials.new(Path(image).stem or "Fitted")
    mats[k] = mat
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    shader = nodes.get('Principled BSDF')
    pin = shader.inputs
    pin['Base Color'].default_value = color
    pin['Metallic'].default_value = m
    pin['Roughness'].default_value = .29 if concrete else r
    if color[3] < .95:
        pin['Transmission Weight'].default_value = .91
        pin['Roughness'].default_value = .11
    if max(emit)>0:
        pin['Emission Color'].default_value = (*emit,1.)
        pin['Emission Strength'].default_value = 2.3
    for path,is_normal in [(image,False),(normal,True)]:
        src = ROOT/path.removeprefix('res://')
        if not src.is_file() or src.suffix.lower() not in ['.jpg','.png','.jpeg']: continue
        node = nodes.new('ShaderNodeTexImage')
        node.image = bpy.data.images.load(str(src),check_existing=True)
        if 'brick_wall_001' in path:
            node.projection = 'BOX'
            tex = nodes.new("ShaderNodeTexCoord")
            mul = nodes.new("ShaderNodeVectorMath")
            mul.operation = "SCALE"
            mul.inputs['Scale'].default_value = .4
            link(tex.outputs['Object'],mul.inputs[0])
            link(mul.outputs[0],node.inputs[0])
        if is_normal:
            node.image.colorspace_settings.name = 'Non-Color'
            norm = nodes.new('ShaderNodeNormalMap')
            norm.inputs["Strength"].default_value = .6
            link(node.outputs[0],norm.inputs['Color'])
            link(norm.outputs[0],pin['Normal'])
        else:
            mul = nodes.new('ShaderNodeMixRGB')
            mul.blend_type='MULTIPLY'
            mul.inputs[0].default_value = 1
            mul.inputs[2].default_value = color
            link(node.outputs[0],mul.inputs[1])
            link(mul.outputs[0],pin['Base Color'])
            if src.suffix=='.png':
                link(node.outputs["Alpha"],pin["Alpha"])
    return mat

with (folder/'survey.bin').open('rb') as raw:
    for label,n,t,f,color,r,m,image,normal,emit,*_ in data['parts']:
        pts = np.fromfile(raw,'<f4',n*3).reshape(-1,3)
        uv = np.fromfile(raw,'<f4',t*2).reshape(-1,2)
        faces = np.fromfile(raw,'<i4',f).reshape(-1,3)[:,::-1]
        if not f or 'Runoff' in label or 'WallStorytelling' in label: continue
        mesh = bpy.data.meshes.new(label)
        points = pts[:,[0,2,1]] * [1,-1,1]
        mesh.from_pydata(points.tolist(),[],faces.tolist())
        ob = bpy.data.objects.new(label,mesh)
        sc.collection.objects.link(ob)
        ground = 'PhotographicAlleyPavement' in label
        if ground: uv = pts[:,[0,2]]*.5
        if len(uv):
            uv[:,1] = 1.-uv[:,1]
            mesh.uv_layers.new().data.foreach_set('uv',np.ascontiguousarray(uv[faces].ravel(),dtype='f'))
        mesh.materials.append(material(color,r,m,image,normal,emit,ground))
    assert not raw.read(1)
for pos,axis,col,energy,angle,name in data['lights']:
    lamp = bpy.data.lights.new(name,"SPOT" if angle else "POINT")
    lamp.energy = energy*(31 if angle else 14)
    lamp.color = col
    lamp.shadow_soft_size = .13
    if angle: lamp.spot_size=math.radians(angle*2)
    ob = bpy.data.objects.new(name,lamp)
    sc.collection.objects.link(ob)
    ob.location=vec(pos)
    ob.rotation_euler=vec(axis).to_track_quat('-Z','Y').to_euler()
cam = bpy.data.cameras.new('Pedestrian 65 vertical')
cam.sensor_fit='VERTICAL'
cam.lens = cam.sensor_height/(2*math.tan(math.radians(65/2)))
sc.camera = bpy.data.objects.new('Review',cam)
sc.collection.objects.link(sc.camera)
for key,eye,target in data.get('cameras') or [
    ('night',(.12,1.72,-10.8),(.4,2.32,1.5)),
    ('shop',(.8,1.65,-4.45),(-2.65,1.56,-1.75)),
    ('door',(.68,1.65,-.64),(-3.2,1.52,.8)),
    ('upper',(.4,1.7,-7.8),(-.8,5.6,-2.85))]:
    sc.camera.location = vec(eye)
    sc.camera.rotation_euler = (vec(target)-vec(eye)).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath = str(dest/(key+'.jpg'))
    if key=='night' or data.get("cameras"):
        bpy.ops.wm.save_as_mainfile(filepath=str(dest/(key+'.blend')),compress=True,relative_remap=False)
    bpy.ops.render.render(write_still=True)
