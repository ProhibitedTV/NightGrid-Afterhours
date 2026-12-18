"""CPU site studies from tools/qa/review_city.gd. Offline review only.
Road and street positions from Godot, simplified materials and review water.
Use Blender --background --factory-startup --threads 4.
"""
import json
import struct
import sys
from pathlib import Path

sys.path.insert(0,str(Path(__file__).resolve().parent))
from review_high_street import (bpy, library, OUT, MODELS, scene, sky,
                                place, take, surface, light, pi)

def finish(label,colour,rough=.7,metal=0.):
    mat=bpy.data.materials.new(label)
    mat.use_nodes=True
    bs=mat.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=(*colour,1.)
    bs.inputs['Metallic'].default_value=metal
    bs.inputs['Roughness'].default_value=rough
    return mat

paints={k:finish(k,v) for k,v in {
    'WearingCourse':(.061,.070,.075), 'Footway':(.39,.376,.34),
    'QuayConcrete':(.287,.31,.316),'PaintedTruss':(.701,.113,.047),
    'MarineSteel':(.052,.082,.11),'PierLamps':(.98,.781,.54),
    'SafetyOchre':(.96,.534,.084),'ReflectiveWhite':(.93,.918,.847),
    'NavigationLight':(.111,.864,.725)}.items()}
config=json.loads((OUT/'civil.json').read_text())
sky.inputs['Strength'].default_value=.61
scene.cycles.samples=7
with (OUT/'civil.bin').open('rb') as file:
    while size:=file.read(4):
        key=file.read(struct.unpack('<I',size)[0]).decode()
        nv,ni=struct.unpack('<II',file.read(8))
        pts=[(x,-z,y) for x,y,z in struct.iter_unpack('<fff',file.read(nv*12))]
        indices=[(a,c,b) for a,b,c in struct.iter_unpack('<III',file.read(ni*4))]
        mesh=bpy.data.meshes.new(key)
        mesh.from_pydata(pts,[],indices)
        mesh.materials.append(paints[key])
        obj=bpy.data.objects.new(key,mesh)
        scene.collection.objects.link(obj)
x,y,z=config['pier']
surface((x,-z,-1.65),(3700,3400,1.),(.027,.119,.165))
water=bpy.context.object.data.materials[0].node_tree
bs=water.nodes.get('Principled BSDF')
bs.inputs['Roughness'].default_value=.26
noise=water.nodes.new('ShaderNodeTexNoise')
noise.inputs['Scale'].default_value=1473
bump=water.nodes.new('ShaderNodeBump')
bump.inputs['Distance'].default_value=.12
water.links.new(noise.outputs[0],bump.inputs['Height'])
water.links.new(bump.outputs[0],bs.inputs['Normal'])
light((25,-65,51),3.21,0,(0,0,0),kind='SUN')
take("crossing",(x-174,-z-263,109),(x,-z,31),30)

# Existing sourced roadside tree. Show leaf coverage in the study.
tree=MODELS.parent/'cascadia/tree_small_02_0.glb'
raw=tree.read_bytes()
header=json.loads(raw[20:20+struct.unpack_from('<I',raw,12)[0]])
# The source relies on Godot assigning its three surface finishes.
# Annotate the review copy, retaining original geometry and UVs.
slots=['tree_small_02_branch','tree_small_02_leaves','tree_small_02']
header['materials']=[{'name':key} for key in slots]
for i,primitive in enumerate(header['meshes'][0]['primitives']):
    primitive['material']=i
doc=json.dumps(header,separators=(',',':')).encode()
doc+=b' '*(-len(doc)%4)
body=raw[20+struct.unpack_from('<I',raw,12)[0]:]
copy=OUT/'canopy-review.glb'
copy.write_bytes(raw[:8]+struct.pack('<II',20+len(doc)+len(body),len(doc))+b'JSON'+doc+body)
before=set(scene.objects)
bpy.ops.import_scene.gltf(filepath=str(copy))
for o in set(scene.objects)-before:
    if o.type!='MESH':
        continue
    library['Canopy']=o.data
    for slot in o.material_slots:
        key=slot.material.name
        assert key in slots
        mat=finish(key+'Review',(.09,.16,.045))
        slot.material=mat
        texture=mat.node_tree.nodes.new('ShaderNodeTexImage')
        texture.image=bpy.data.images.load(str(tree.parent/(key+'_diff_1k.jpg')))
        mat.node_tree.links.new(texture.outputs['Color'],mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
        if key.endswith('leaves'):
            alpha=mat.node_tree.nodes.new('ShaderNodeTexImage')
            alpha.image=bpy.data.images.load(str(tree.parent/(key+'_alpha_1k.png')))
            mat.node_tree.links.new(alpha.outputs['Color'],mat.node_tree.nodes.get('Principled BSDF').inputs['Alpha'])
    bpy.data.objects.remove(o,do_unlink=True)
for label,x,y,z,yaw,scale,*args in config['objects']:
    if label=='Lettering':
        bpy.ops.object.text_add(location=(x,-z,y),rotation=(pi/2,0,yaw))
        font=bpy.context.object.data
        font.align_x='CENTER'
        font.align_y='CENTER'
        font.body=args[0]
        font.size=scale
        font.materials.append(paints['ReflectiveWhite'])
    else:
        place(label,x,z,y,yaw).scale=(scale,)*3
x,_,z=config['town']
surface((x,-z,-1.05),(1600,1600,1.),(.12,.143,.083))
light((-2,6,5),3.2,0,(0,0,0),kind='SUN')
take("saltmere",(x+15,-z+8,5.33),(x-5,-z-22,4.385),29)
take("market",(x+15,-z-14.2,1.796),(x+8.6,-z-26,2.646),25)
