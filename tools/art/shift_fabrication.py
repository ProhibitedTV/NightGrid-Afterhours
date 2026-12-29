"""Blender 5.3 • Night Shift service spine. All dimensions are Godot site metres.
Run from project root with --python tools/art/shift_fabrication.py -- survey_dir source_dir
"""
import bpy, bmesh, numpy as np
import sys, math, json, struct, zlib
from pathlib import Path
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
from math import sin, cos, pi, tau, exp

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'assets/models/nightgrid/brickwater_alley'
survey, source = map(Path,sys.argv[sys.argv.index('--')+1:][:2])
bpy.ops.wm.read_factory_settings(use_empty=True)
# Different substrates share a single draw. UV2 carries finish ID and visibility.
IRON, STEEL, PIPE, COPPER, OXIDE, CANVAS, EDGE, LENS, SCREEN, WOOD, TILE, RUBBER, BRASS, ENAMEL, LEAF = range(15)
points, polys, ids, print_uv = [], [], [], {}
def vert(x,y,z):
    points.append((x,-z,y))
    return len(points)-1

def face(f,kind):
    polys.append(f)
    ids.append(kind)

def tube(path,r,k,s=10):
    """Joined rings with transported axes. The last ring is capped at its fitting."""
    p=list(map(V,path))
    prev=None
    up=None
    for i,at in enumerate(p):
        axis=(p[min(i+1,len(p)-1)]-p[max(0,i-1)]).normalized()
        if up is None: up=axis.orthogonal().normalized()
        cross=axis.cross(up).normalized()
        up=cross.cross(axis).normalized()
        ring=[vert(*(at+r*(up*cos(tau*j/s)+cross*sin(tau*j/s)))) for j in range(s)]
        if prev is None: face(ring[::-1],k)
        else:
            for j in range(s): face([prev[j-1],prev[j],ring[j],ring[j-1]],k)
        prev=ring
    face(prev,k)

def post(x,y,z,d,r,k,s=10):
    tube([(x,y,z),(x,y+d,z)],r,k,s)

def rail(a,b,w,h,k):
    a,b=V(a),V(b)
    v=(b-a).normalized()
    side=v.cross(V((0,1,0)))
    if side.length<.01: side=V((1,0,0))
    side=side.normalized()
    normal=v.cross(side)
    ring=[vert(*(p+u*side*w/2+t*normal*h/2)) for p in [a,b] for u,t in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    face(ring[:4][::-1],k)
    face(ring[4:],k)
    for j in range(4): face([ring[j-1 if j else 3],ring[j],ring[j+4],ring[(j-1)%4+4]],k)

def section(x,y,z,w,h,d,k):
    rail((x,y,z-d/2),(x,y,z+d/2),w,h,k)

def label(x,y,z,w,h,slot,sign):
    # Atlas artwork sits on a folded face. +X facing signs read toward -Z.
    print_uv[len(polys)]=[(.01,.005+slot/4),(.99,.005+slot/4),(.99,.245+slot/4),(.01,.245+slot/4)]
    face([vert(x,y+h/2,z+sign*w/2),vert(x,y+h/2,z-sign*w/2),
          vert(x,y-h/2,z-sign*w/2),vert(x,y-h/2,z+sign*w/2)],20+slot)

def flange(x,y,z,sign,k=IRON):
    section(x+.018*sign,y,z,.048,.29,.19,k)
    for t in [-.098,.098]:
        for dz in [-.052,.052]:
            tube([(x,y+t,z+dz),(x+.059*sign,y+t,z+dz)],.017,STEEL,6)

def luminaire(x,y,z,length):
    section(x,y,z,.186,.078,length,IRON)
    section(x,y-.042,z,.157,.042,length-.055,EDGE)
    section(x,y-.068,z,.122,.026,length-.106,LENS)
    for dz in [-.45,0,.45]: section(x,y-.051,z+length*dz,.169,.073,.014,STEEL)

# The public window is between -6.57 and -4.83. Retractable scalloped shade
# spans the reveal but clears the caged fixture and the condenser above.
for z in (-6.83,-4.52):
    flange(-2.65,2.92,z,1)
    rail((-2.60,2.95,z),(-1.47,2.64,z),.056,.048,STEEL)
    rail((-2.61,2.79,z),(-2.09,2.53,z),.043,.035,IRON)
    rail((-2.09,2.53,z),(-1.47,2.64,z),.043,.035,IRON)
    for x,y in [(-2.09,2.53),(-1.47,2.64)]:
        tube([(x,y,z-.048),(x,y,z+.048)],.041,BRASS)
for x,y,r in [(-2.56,3.04,.081),(-1.48,2.68,.036)]:
    tube([(x,y,-6.91),(x,y,-4.45)],r,IRON,16)
for i in range(12):
    z=-6.875+i*.2
    k=CANVAS if i%3 else EDGE
    front=[]
    for j in range(9):
        zz=z+.025*j
        yy=.008*sin(pi*j/8)
        front.append([vert(-2.58,3.106+yy,zz),vert(-1.445,2.712+yy,zz),vert(-1.437,2.564-.056*sin(pi*j/8),zz)])
        if j:
            for row in (0,1):
                a,b=front[-2],front[-1]
                face([a[row],b[row],b[row+1],a[row+1]],k)
luminaire(-2.31,2.817,-5.68,1.76)
for z in [-6.35,-5.01]: section(-2.47,2.848,z,.36,.035,.044,IRON)
tube([(-2.65,3.14,-4.41),(-2.4,3.14,-4.41),(-2.31,3.04,-4.42),(-2.31,2.82,-4.83)],.014,RUBBER)
# Return ledge, green herb tins, gaskets and an engraved opening-hours plate.
section(-2.529,.607,-5.69,.296,.075,1.92,WOOD)
for z in (-6.48,-4.94):
    rail((-2.64,.404,z),(-2.418,.577,z),.027,.045,IRON)
for z in (-6.36,-5.98,-4.98):
    post(-2.515,.645,z,.14,.098,OXIDE,16)
    post(-2.515,.771,z,.03,.107,BRASS,16)
    post(-2.515,.796,z,.007,.091,IRON)
    for j in range(11):
        u=2.4*j+z
        start=V((-2.515,.8,z))
        tip=V((.114*sin(u),.14+.078*cos(7*u),.13*cos(u)))
        mid=start+tip*.56+V((0,.04,0))
        side=V((.036*cos(u),0,-.036*sin(u)))
        a,b,c,d,e=[vert(*p) for p in (start,mid+side,mid+V((0,.015,0)),mid-side,start+tip)]
        face([a,b,c],LEAF);face([a,c,d],LEAF);face([c,b,e],LEAF);face([d,c,e],LEAF)
section(-2.573,1.53,-4.46,.12,.32,.51,OXIDE)
label(-2.509,1.53,-4.46,.47,.236,0,1)
# Downspout and fixture below the existing rain hood over the moving door.
luminaire(-2.18,3.018,.90,1.31)
for z in [.38,1.42]: post(-2.18,3.044,z,.24,.013,STEEL)
tube([(-2.65,3.07,.17),(-2.26,3.07,.17),(-2.18,3.03,.27)],.014,IRON)
section(-1.73,3.15,.906,.094,.079,1.99,COPPER)
tube([(-1.735,3.15,-.071),(-1.765,3.04,-.071),(-2.438,2.84,-.071),(-2.54,2.71,-.071),(-2.54,.35,-.071),(-2.45,.245,-.071),(-2.339,.245,-.071)],.046,COPPER,16)
for y in [.56,1.78,2.56]:
    post(-2.54,y,-.071,.072,.057,IRON,14)
    section(-2.603,y+.035,-.071,.098,.04,.084,STEEL)
# Galvanized spine carrying district heat, insulated return and data.
for y,x,r,k in [(4.09,2.844,.086,PIPE),(3.865,2.844,.057,COPPER)]:
    tube([(3.08,y,-10.16),(2.926,y,-10.16),(x,y,-10.034),(x,y,2.1),(2.92,y,2.22),(3.08,y,2.22)],r,k,14)
    for z in [-9.7,-8.16,-6.3,-4.76,-3.13,-1.54,.14,1.78]:
        tube([(x,y,z-.048),(x,y,z+.048)],r+.014,STEEL,12)
for z in [-9.7,-8.16,-6.3,-4.76,-3.13,-1.54,.14,1.78]:
    flange(3.05,3.98,z,-1)
    section(2.84,3.765,z,.407,.048,.057,IRON)
    rail((3.026,3.43,z),(2.674,3.741,z),.048,.031,STEEL)
    section(3.012,3.5,z,.084,.22,.097,IRON)
# Open ladder tray lands on the masonry band under the first sills.
# Clear the chase camera, escape at z <= -3.65, AC starting at y=5.30
# and condensate line at z=-2.76. Hanger tops are below y=5.19.
for x,sgn in [(-2.65,1),(3.05,-1)]:
    for z in [-2.59,-2.08]:
        flange(x,5.04,z,sgn)
        rail((x,4.71,z),(x+.534*sgn,5.04,z),.05,.064,STEEL)
        section(x+.024*sgn,4.73,z,.06,.18,.12,IRON)
for z in [-2.59,-2.08]:
    for y in [5.02,5.16]: section(.2,y,z,5.68,.036,.055,STEEL)
    for x in np.linspace(-2.52,2.93,14): section(x,5.09,z,.032,.14,.039,IRON)
for x in np.linspace(-2.52,2.93,22): section(x,5.022,-2.335,.033,.033,.52,IRON)
for i in range(5):
    z=-2.51+i*.088
    tube([(-2.67,5.088,z),(3.06,5.088,z)],.038,PIPE if i==0 else RUBBER)
for i in range(3):
    tube([(x,5.048-(.205+.03*i)*sin(pi*(x+2.65)/5.70),-2.25+.033*i) for x in np.linspace(-2.65,3.05,25)],.014,RUBBER,8)
# East power and heat meters share a weather shield, raceway, and lockout panel.
for z in [-6.16,-5.95,-5.78,-5.59,-5.42]:
    tube([(2.93,2.16,z),(2.93,2.43,z),(2.70,2.64,z),(2.70,3.73,z)],.023,STEEL)
    for y in (2.35,2.82,3.5): post(2.93 if y<2.5 else 2.70,y,z,.051,.033,IRON)
for y in [2.81,3.48]: section(2.871,y,-5.79,.374,.049,1.1,IRON)
section(2.944,1.61,-5.78,.238,1.30,1.18,IRON)
for z in (-6.056,-5.51):
    section(2.822,1.61,z,.065,1.209,.524,ENAMEL)
    for y in [1.15,1.99]: post(2.788,y,z-.229,.133,.019,STEEL)
    for y in np.arange(1.11,1.34,.039):
        section(2.78,y,z,.035,.019,.313,IRON)
    for r,x,k in [(.174,2.752,IRON),(.152,2.724,STEEL),(.131,2.712,RUBBER)]:
        tube([(2.81,1.846,z),(x,1.846,z)],r,k,24)
    section(2.70,1.847,z,.027,.093,.171,SCREEN)
    for j in range(4): section(2.686,1.85,z-.062+j*.039,.01,.058,.013,IRON)
    label(2.781,1.457,z,.352,.171,1,-1)
section(2.804,2.28,-5.78,.532,.06,1.286,STEEL)
section(2.536,2.25,-5.78,.024,.107,1.283,OXIDE)
luminaire(2.634,2.17,-5.78,.95)
for z in [-6.11,-5.82,-5.55]:
    post(2.934,.15,z,.876,.037,IRON)
    for y in [.39,.83]: post(2.934,y,z,.061,.045,STEEL)
# Wayfinding plates on each service. The door arc remains clear.
for x,y,z,sgn,slot in [(-2.65,1.74,-1.38,1,2),(3.05,1.96,3.117,-1,3)]:
    section(x+.045*sgn,y,z,.11,.53,1.02,IRON)
    label(x+.106*sgn,y,z,.998,.49,slot,sgn)
    for zz in [z-.46,z+.46]:
        for yy in [y-.211,y+.211]:
            tube([(x+.1*sgn,yy,zz),(x+.116*sgn,yy,zz)],.012,STEEL,6)
def normalize_color(code):
    rgb=tuple(int(code[i:i+2],16)/255 for i in (0,2,4))
    return tuple(((c+.055)/1.055)**2.4 for c in rgb)+(1.,)

palette=[normalize_color(n) for n in (
    "424643","abb5ac","648186","aa6849","b55233","ae5430","e7bd81","ffe3b0",
    "96deda","b8844d","ddd9c9","242729","caa267","98a699","75915a")]
mesh=bpy.data.meshes.new("ShiftSpine")
mesh.from_pydata(points,[],polys)
mesh.update()
frame=bpy.data.objects.new("MorrowServiceWorks",mesh)
bpy.context.collection.objects.link(frame)
bpy.context.view_layer.objects.active=frame
frame.select_set(True)
uv=mesh.uv_layers.new(name="Metres")
uv2=mesh.uv_layers.new(name="Finish")
tints=mesh.color_attributes.new(name="FinishColor",type='BYTE_COLOR',domain='CORNER')
mesh.color_attributes.active_color=tints
for face in mesh.polygons:
    k=ids[face.index]
    axis=max(range(3),key=lambda x:abs(face.normal[x]))
    for j,loop in enumerate(face.loop_indices):
        p=points[mesh.loops[loop].vertex_index]
        coord=[p[i] for i in range(3) if i!=axis]
        uv.data[loop].uv=print_uv[face.index][j] if k>=20 else coord
        uv2.data[loop].uv=((k+.5)/32,0.)
        tints.data[loop].color=palette[k] if k<20 else (1,1,1,1)
mesh.uv_layers.active_index=0
# Survey geometry is in the original Godot coordinate system.
raw_pts=[]; raw_faces=[]
with (survey/'survey.bin').open('rb') as stream:
    for name,n,t,f,c,*_ in json.loads((survey/'survey.json').read_bytes())['parts']:
        vertices=np.fromfile(stream,'<f4',3*n).reshape(-1,3)
        stream.seek(8*t,1)
        index=np.fromfile(stream,'<i4',f).reshape(-1,3)
        if c[3]<.8 or any(x in name for x in ('Runoff','Pavement','Paper','WallStorytelling','Tag')):continue
        raw_faces.extend((index+len(raw_pts)).tolist())
        raw_pts.extend(vertices.tolist())
raw_faces.extend([[i+len(raw_pts) for i in f] for f in polys])
raw_pts.extend((x,y,-z) for x,z,y in points)
tree=BVHTree.FromPolygons(raw_pts,raw_faces)
directions=[V((cos(i*2.39996)*math.sqrt(1-t*t),t,sin(i*2.39996)*math.sqrt(1-t*t))) for i in range(25) for t in [(i+.5)*.08-1]]
def visibility(at,n,radius):
    total=shadow=0.
    start=at+n*.007
    for ray in directions:
        power=ray.dot(n)
        if power<=0:continue
        total+=power
        d=tree.ray_cast(start,ray,radius)[3]
        if d is not None:shadow+=power*(1-d/radius)
    return min(1.,shadow/max(total,.001))

for f in mesh.polygons:
    normal=V((f.normal.x,f.normal.z,-f.normal.y))
    occl=visibility(V((f.center.x,f.center.z,-f.center.y)),normal,.35)
    for i in f.loop_indices: uv2.data[i].uv.y=occl
bevel=frame.modifiers.new("Folded hems and rolled edges","BEVEL")
bevel.width=.0038
bevel.segments=1
bevel.limit_method='ANGLE'
bevel.angle_limit=math.radians(47)
bevel.harden_normals=True
bevel.use_clamp_overlap=True
weighted=frame.modifiers.new("Area weighted panel normals","WEIGHTED_NORMAL")
weighted.keep_sharp=True
bpy.ops.wm.save_as_mainfile(filepath=str(source/'fabrication.blend'),compress=True)
sys.path.insert(0, str(Path(__file__).resolve().parent))
from clean_shift_glb import clean
raw_export = source/'service_spine.raw.glb'
bpy.ops.export_scene.gltf(filepath=str(raw_export),export_format='GLB',
    export_apply=True,export_yup=True,export_materials='NONE',export_vertex_color='ACTIVE',
    export_all_vertex_colors=True,export_texcoords=True,export_normals=True)
payload, removed = clean(raw_export.read_bytes())
print("Collapsed service triangles removed", removed)
(OUT/'service_spine.glb').write_bytes(payload)
# R local visibility, G indirect task response, B rain shelter, A drainage
# residue. Pixel centres are in metres. Do not include sunlight or exposure.
def bake():
    h,w=384,112
    def block(k,b):
        return struct.pack('>I',len(b))+k+b+struct.pack('>I',zlib.crc32(k+b)&0xffffffff)
    lamps=[(-2.31,2.741,-5.68,1.62),(-2.18,2.948,.9,1.09),(2.634,2.09,-5.78,.8)]
    rows=[]
    for j in range(h):
        z=-12+(j+.5)*20/h
        row=bytearray([0])
        for slab in range(3):
            for i in range(w):
                u=(i+.5)/w
                x,y,n=[(-2.61+u*5.62,.143,(0,1,0)),(-2.631,.15+4.65*u,(1,0,0)),(3.033,.15+4.65*u,(-1,0,0))][slab]
                p=V((x,y,z));normal=V(n)
                ao=visibility(p,normal,1.35)
                task=0.
                for a,b,c,length in lamps:
                    if y>b or abs(x-a)>3.9 or abs(z-c)>4:continue
                    for offset in [-.44,0,.44]:
                        delta=V((a,b,c+length*offset))-p
                        d=delta.length
                        direction=delta.normalized()
                        if direction.dot(normal)<=0:continue
                        visible=tree.ray_cast(p+.015*normal,direction,max(0,d-.08))[0] is None
                        task+=(1 if visible else .145)*(.15+.85*direction.y)*(.24+.76*direction.dot(normal))/(.6+d*d)
                dry=sum(tree.ray_cast(p+.035*normal,V((dx,1,dz)),5.4)[0] is not None for dx,dz in [(0,0),(.07,.03),(-.07,.01),(.04,-.09),(-.04,-.06)])/5
                stain=0.
                if slab==1:
                    for pos,top in [(-6.83,2.9),(-4.52,2.9),(-6.12,3.63),(-.07,2.64)]:
                        if y<top:stain+=exp(-((z-pos+.018*sin(y*4))/(.04+.024*(top-y)))**2)*exp((y-top)*.68)
                elif slab==2:
                    for pos in [-9.7,-8.16,-6.3,-4.76,-3.13,-1.54,.14,1.78]:
                        if y<3.84:stain+=exp(-((z-pos+.01*cos(y*6))/.061)**2)*exp((y-3.84)*.86)
                else:
                    stain=exp(-((x+2.33)**2+(z+.07)**2)/.16)
                row.extend(int(255*min(1,max(0,v))+.5) for v in (ao,math.sqrt(task*.5),dry,stain))
        rows.append(row)
    png=b'\x89PNG\r\n\x1a\n'+block(b'IHDR',struct.pack('>2I5B',w*3,h,8,6,0,0,0))+block(b'IDAT',zlib.compress(b''.join(rows),9))+block(b'IEND',b'')
    (OUT/'shift_receivers.png').write_bytes(png)
bake()
print("SHIFT geometry",len(points),len(polys),"receivers",len(raw_faces))
