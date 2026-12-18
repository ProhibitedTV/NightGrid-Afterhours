"""Offline geometry review only. Run via Blender --background --threads 4.
These images show the source GLB in Cycles, not NightGrid gameplay.
"""
from pathlib import Path
from math import pi
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
MODELS = ROOT/"assets/models/nightgrid"
OUT = ROOT/"qa-output/city/review"
OUT.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(MODELS/"high_street/street.glb"))
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 7
scene.cycles.use_denoising = True
scene.cycles.denoising_use_gpu = False
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
scene.render.resolution_percentage = 100
scene.world = bpy.data.worlds.new("Sky")
scene.world.use_nodes = True
sky = scene.world.node_tree.nodes.get('Background')
sky.inputs['Color'].default_value = (.40,.59,.84,1.)
library = {o.name:o.data for o in scene.objects if o.type=='MESH'}
for o in list(scene.objects):
    bpy.data.objects.remove(o,do_unlink=True)

for label,texture in [('Kiln','brick'),('Gunmetal','steel'),('Slate','roof')]:
    tree = bpy.data.materials[label].node_tree
    bs = tree.nodes.get('Principled BSDF')
    for kind,suffix in [('base','jpg'),('normal','jpg'),('arm','png')]:
        node = tree.nodes.new('ShaderNodeTexImage')
        node.image = bpy.data.images.load(str(MODELS/'crane_gear/textures'/f'{texture}_{kind}_1k.{suffix}'))
        if kind!='base':
            node.image.colorspace_settings.name = 'Non-Color'
        if kind=='base':
            tree.links.new(node.outputs['Color'],bs.inputs['Base Color'])
        elif kind=='normal':
            norm = tree.nodes.new('ShaderNodeNormalMap')
            norm.inputs['Strength'].default_value=.71
            tree.links.new(node.outputs['Color'],norm.inputs['Color'])
            tree.links.new(norm.outputs[0],bs.inputs['Normal'])
        else:
            sep = tree.nodes.new('ShaderNodeSeparateColor')
            tree.links.new(node.outputs['Color'],sep.inputs[0])
            tree.links.new(sep.outputs[1],bs.inputs['Roughness'])
bs = bpy.data.materials['Opal'].node_tree.nodes.get('Principled BSDF')
bs.inputs['Emission Color'].default_value=(1.,.56,.215,1.)
bs.inputs['Emission Strength'].default_value=1.8

bs = bpy.data.materials['Laminated'].node_tree.nodes.get('Principled BSDF')
bs.inputs['Alpha'].default_value=.14

def place(label,x=0,z=0,y=0,yaw=0):
    o=bpy.data.objects.new(label,library[label])
    scene.collection.objects.link(o)
    o.location=(x,-z,y)
    o.rotation_euler.z=yaw
    return o

def surface(at,size,color):
    bpy.ops.mesh.primitive_cube_add(size=1,location=at)
    o=bpy.context.object
    o.dimensions=size
    mat=bpy.data.materials.new('Review shell')
    mat.use_nodes=True
    mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(*color,1)
    o.data.materials.append(mat)

def aim(o,at):
    o.rotation_euler=(Vector(at)-o.location).to_track_quat('-Z','Y').to_euler()

def light(at,watts,size,look,color=(1.,.68,.39),kind='AREA'):
    bpy.ops.object.light_add(type=kind,location=at)
    o=bpy.context.object
    o.data.energy=watts
    o.data.color=color
    if kind=='AREA':
        o.data.size=size
    aim(o,look)

def take(label,eye,look,lens):
    bpy.ops.object.camera_add(location=eye)
    scene.camera=bpy.context.object
    scene.camera.data.lens=lens
    aim(scene.camera,look)
    scene.render.filepath=str(OUT/(label+'.png'))
    bpy.ops.render.render(write_still=True)

def review():
    sky.inputs['Strength'].default_value=.54
    surface((0,0,-.4),(600,600,.8),(.068,.076,.082))
    surface((0,-4.2,.035),(44,9,.14),(.275,.246,.203))
    for i,name in enumerate(['Lodge','Arcade','Foundry']):
        place(name,(i-1)*14.28,-.3 if i==1 else 0,.016)
        place('BenchSeat',(i-1)*14.28+2.7,7.85,.105)
    light((-28,-18,20),3.75,0,(0,0,0),kind='SUN')
    take("facades",(23,-41,5.25),(1,0,7.3),32)
    take("windows",(-9,-14,1.72),(.4,-3.3,2.3),33)
    for o in list(scene.objects):
        bpy.data.objects.remove(o,do_unlink=True)

    sky.inputs['Strength'].default_value=.2
    surface((0,0,-.17),(16,18,.34),(.16,.17,.18))
    surface((0,0,5.25),(16.1,18.1,.35),(.026,.036,.052))
    surface((0,8.9,2.5),(16,.30,5.2),(.037,.056,.076))
    place("Till",0,-5.65)
    place("Coffer")
    for x in [-1.32,1.32]:
        place("Pendant",x,-5.34)
    for side in [-1,1]:
        surface((side*7.87,0,2.5),(.30,18,5.25),(.056,.075,.107))
        for j in range(4):
            place('Transom',side*7.701,(j-1.5)*4.18,yaw=-side*pi/2)
        place('Backbar',side*5.71,-8.31)
        for z in [-4.1,.5,4.5]:
            x=side*5.1
            place("Table",x,z)
            place("Pendant",x,z)
            for hand in [-1,1]:
                place("Seat",x+hand*1.187,z,yaw=-hand*pi/2)
            light((x,-z,2.935),123,1.25,(x,-z,.72))
        light((0,-4,3.6),330,4,(side*5,1,1),(.55,.73,1))
        light((side*4,4,3.4),164,2.2,(side*5.71,8,2))
    light((0,5.34,2.95),348,2.7,(0,6,.48))
    take("lounge",(2.15,-7.4,1.68),(-1.1,2.3,1.78),19)

if __name__=="__main__":
    review()
