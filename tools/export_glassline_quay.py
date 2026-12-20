import bpy,sys,math,json,collections
from pathlib import Path
source=Path(sys.argv[sys.argv.index('--')+1])
dest=Path(sys.argv[sys.argv.index('--')+2])
bpy.ops.wm.open_mainfile(filepath=str(source))
bpy.context.view_layer.update()
# Source right-handed rotation to mount on the game's negative-Z street.
# Door target is the existing central 2.8 m gameplay portal. Only the display
# bay is reused; the mock door leaves and all blockout infrastructure are excluded.
display=('Recess back','Terrazzo sill','Deep bronze jamb','Transom lintel','Transom rail','Oak display shelf','Dark display plinth','Display stack','Window division','Warm interior canopy','Cast stone header')
canopy=('Tensioned canvas','Awning frame','Canvas valance')
sign=('Enamel shop nameplate','Applied storefront letters')
batches=collections.defaultdict(list)
for o in list(bpy.context.scene.objects):
 if o.type!='MESH' or not o.data.materials: continue
 pts=[o.matrix_world@v.co for v in o.data.vertices]
 if not pts: continue
 x=sum(v.x for v in pts)/len(pts)
 if o.name.startswith(display) and -9.12<x<-6.65: mode='window'
 elif o.name.startswith(canopy+sign) and -8.65<x<-4.60: mode='awning' if o.name.startswith(canopy) else 'sign'
 elif o.name.startswith(('Raked brick pier','Cut stone plinth','Cut stone pier cap')) and -9.35<x<-9.0:mode='window'
 else:continue
 if o.name.startswith('Applied storefront letters'):
  dec=o.modifiers.new('Remove subpixel bevel facets','DECIMATE');dec.decimate_type='DISSOLVE';dec.angle_limit=math.radians(12)
  e=o.evaluated_get(bpy.context.evaluated_depsgraph_get());g=e.to_mesh()
  pts=[o.matrix_world@v.co for v in g.vertices];faces=[tuple(f.vertices) for f in g.polygons];e.to_mesh_clear()
 else: faces=[tuple(f.vertices) for f in o.data.polygons]
 out=[]
 for p in pts:
  u=-(p.x+5.35);back=-(p.y+1.8);h=p.z-.21
  if mode=='awning':u=(u-1.25)*1.18+1.10;h+=1.00;back*=.64
  if mode=='sign':u-=.15;h+=.97
  if mode=='window':back*=.64
  back=max(back,.012)
  out.append((u,back,h))
 batches[o.data.materials[0]].append((out,faces))
bpy.ops.object.select_all(action='DESELECT')
count=0
for m,rows in batches.items():
 v=[];f=[]
 for p,faces in rows:
  s=len(v);v.extend(p);f.extend(tuple(s+i for i in seq) for seq in faces)
 d=bpy.data.meshes.new(m.name);d.from_pydata(v,[],f);d.update()
 node=bpy.data.objects.new('Quay '+m.name,d);bpy.context.collection.objects.link(node);d.materials.append(m);node.select_set(True)
 count+=sum(len(p.vertices)-2 for p in d.polygons)
assert 6<=len(batches)<=14 and 2000<count<14000,(len(batches),count)
bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',use_selection=True)
print(json.dumps({'triangles':count,'material_groups':len(batches)}))
