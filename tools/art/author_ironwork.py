"""NightGrid exterior game props. Run in Blender 5.3 with --background --factory-startup."""
import math
from pathlib import Path
import bpy
import bmesh
import numpy as np
from mathutils import Vector
from math import cos, sin, pi

OUT = Path(__file__).resolve().parents[2] / "assets/models/nightgrid/ironwork"
OUT.mkdir(exist_ok=True, parents=True)
# Artwork coordinates in millimetres, grip origin at the character hand.
# Each finish stores display colour, metallic and roughness.
steel = ("464a50", .86, .38)
black = ("24272b", .68, .42)
oxide = ("353e43", .77, .36)
titan = ("717572", .84, .33)
nickel = ("a5a297", .88, .31)
rubber = ("242221", .02, .76)
grip = ("3c3935", .03, .65)
void = ("0d1012", .05, .88)
bronze = ("795533", .74, .36)
tan = ("725c40", .42, .52)
wood = ("512f21", .01, .43)
grain = ("492a21", .03, .58)
ink = ("d6ceaf", .16, .55)
red = ("a74927", .11, .46)
canvas = ("454f44", .03, .77)
slate = ("303a3c", .49, .52)
amber = ("c4995c", .25, .46)
parts = []
def reset():
    parts.clear()
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    bpy.context.scene.unit_settings.system = 'METRIC'

def add(verts, faces, mat, bevel=0, segments=2):
    bm=bmesh.new()
    vs=[bm.verts.new((z,-x,y)) for x,y,z in verts]
    for face in faces:
        bm.faces.new([vs[i] for i in face])
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.normal_update()
    if bevel:
        edges=[e for e in bm.edges if e.calc_face_angle(0)>.56]
        bmesh.ops.bevel(bm,geom=edges,offset=bevel,segments=segments,
                        affect='EDGES',profile=.5,clamp_overlap=True)
    bm.normal_update()
    parts.append((bm,mat))

def prism(profile, depth, mat, bevel=.6, center=0, segments=2):
    n=len(profile)
    verts=[(x,y,center+s*depth*.5) for s in (-1,1) for x,y in profile]
    faces=[list(range(n)), list(range(n,2*n))]
    faces+= [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    add(verts,faces,mat,bevel,segments)

def plate(x,y,z,l,h,w,mat,b=.5,slant=0):
    prism([(x+s*l/2+t*slant/2,y+t*h/2) for s,t in [(-1,-1),(1,-1),(1,1),(-1,1)]],
          w,mat,b,z,1 if b<.38 else 2)

def tube(x,y,z,length,r,mat,axis=0,n=20,b=.28):
    v=[]
    for end in (-1,1):
        for i in range(n):
            a=2*pi*i/n
            p=[end*length/2,r*cos(a),r*sin(a)]
            p[0],p[axis]=p[axis],p[0]
            v.append((x+p[0],y+p[1],z+p[2]))
    faces=[list(range(n)),list(range(n,2*n))]
    faces+=[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    add(v,faces,mat,b,1)

def pin(x,y,z,r=3):
    tube(x,y,z,1.45,r,steel,2,14,.2)
    tube(x,y,z+math.copysign(.77,z),.36,r*.48,void,2,6,0)

def mark(text,x,y,z,size,mat):
    # Small stamped maker's mark, readable in the shop viewer.
    curve=bpy.data.curves.new('Stamp','FONT')
    curve.body=text
    curve.align_x='CENTER'
    curve.align_y='CENTER'
    curve.size=size
    curve.extrude=.045
    curve.resolution_u=2
    ob=bpy.data.objects.new('Stamp',curve)
    bpy.context.collection.objects.link(ob)
    mesh=ob.to_mesh()
    bm=bmesh.new()
    bm.from_mesh(mesh)
    for v in bm.verts:
        u,h,d=v.co
        v.co=Vector((z+d*(1 if z>0 else -1),-(x+u*(-1 if z>0 else 1)),y+h))
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    parts.append((bm,mat))
    ob.to_mesh_clear()
    bpy.data.objects.remove(ob,do_unlink=True)

def export(name):
    vertices=[]; faces=[]; colours=[]; finish=[]
    for bm,mat in parts:
        col=tuple(((int(mat[0][i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4))
        start=len(vertices)
        bm.verts.index_update()
        for v in bm.verts:
            vertices.append(v.co*.001)
            # Subtle witness lines only on machined, convex bevels.
            wear=1.0 if mat[1]<.35 else 1.0+.20*min(1.,max([e.calc_face_angle_signed(0) for e in v.link_edges]+[0.]))
            colours.append(tuple(min(1,c*wear) for c in col)+(1.,))
            finish.append((mat[1],mat[2]))
        faces.extend([start+v.index for v in f.verts] for f in bm.faces)
        bm.free()
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    mesh.validate()
    colour=mesh.color_attributes.new(name='Color',type='FLOAT_COLOR',domain='POINT')
    for idx,v in enumerate(colours):
        colour.data[idx].color=v
    mesh.color_attributes.active_color=colour
    mesh.uv_layers.new(name='Surface')
    mesh.uv_layers.new(name='Finish')
    uv,orm=mesh.uv_layers
    for face in mesh.polygons:
        axis=max(range(3),key=lambda i:abs(face.normal[i]))
        for i in face.loop_indices:
            idx=mesh.loops[i].vertex_index
            p=mesh.vertices[idx].co
            uv.data[i].uv=((-p.y if axis==0 else p.x)/.16,(p.z if axis!=2 else -p.y)/.16)
            orm.data[i].uv=finish[idx]
    ob=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active=ob
    ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',
        use_selection=True,export_materials='NONE',export_normals=True,export_texcoords=True,
        export_vertex_color='ACTIVE',export_active_vertex_color_when_no_material=True)
    print("IRONWORK",name,len(mesh.loop_triangles),len(vertices))

def stock(finish, rake=0, wide=False):
    profile=[(-22,33),(12,32),(23,11),(15,5),(3+rake,-75),(-6+rake,-84),(-38+rake,-81),(-35+rake,-65),(-21,5),(-31,12)]
    prism(profile,31 if wide else 29,black,2.5,segments=3)
    for s in [-1,1]:
        prism([(-17,6),(13,5),(0+rake,-70),(-29+rake,-70)],3.8,finish,1.35,15*s)
        for j in range(17):
            y=-9-3*j
            x=-5+(y+9)*(.21-rake/77)
            plate(x,y,s*16.96,21,.95,.46,grain if finish==wood else rubber,.14,1.6)
        for xx,yy in [(-4,-3),(-15+rake,-64)]:
            pin(xx,yy,s*17.25,3.6)
    plate(-18+rake,-82,0,44,8,35,rubber,1.7)
    plate(-18+rake,-77,0,41,1.4,33,steel,.3)

def guard():
    # Slim polygonal silhouette around the opening.
    prism([(12,19),(61,19),(58,-7),(48,-13),(16,-11),(16,-6),(46,-8),(53,-4),(55,14),(12,14)],14,black,1.2)
    prism([(31,16),(40,16),(35,11),(33,3),(37,-2),(33,-2),(28,4),(28,10)],8,steel,.7)
    for s in (-1,1):
        pin(9,20,16*s)
        plate(-7,25,s*16,23,6,4,steel,1.2,1)
        for i in range(4):
            plate(-14+i*3,25,s*18.1,1,4,.7,black,.1)

def sights(end, y):
    for s in [-1,1]:
        plate(-12,y+3,8*s,15,7,7,black,.7)
        tube(-19.6,y+3,8*s,.45,1.4,ink,0,10,0)
    plate(end-13,y+3,0,12,7,5,black,.7)
    plate(end-15,y+5,0,6,2,5.2,red,.23)

def muzzle(x,y,z,r,band):
    # Recess the dark end behind an open bevel to catch a narrow rim.
    n=32
    rings=[(-3,.94),(-2,1),(2,1),(3,.93),(3,.72),(2,.65),(-2,.65)]
    v=[(x+t,y+f*r*cos(i*2*pi/n),z+f*r*sin(i*2*pi/n)) for t,f in rings for i in range(n)]
    faces=[(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i)
           for j in range(len(rings)-1) for i in range(n)]
    faces+=[(i,(i+1)%n,(len(rings)-1)*n+(i+1)%n,(len(rings)-1)*n+i) for i in range(n)]
    add(v,faces,band)
    tube(x+.25,y,z,1,r*.71,void,0,32,0)

def duty():
    reset()
    stock(grip); guard()
    prism([(-32,36),(146,36),(146,16),(64,15),(48,10),(0,10),(-33,19)],31,oxide,1.8)
    prism([(-33,34),(-32,50),(-24,60),(135,60),(147,54),(147,34)],33,steel,2.1,segments=3)
    for s in [-1,1]:
        for x in list(range(-20,8,4))+list(range(107,136,5)):
            plate(x,46,s*16.62,1.8,18,.82,black,.16,4.2)
        plate(53,53,s*16.54,53,10,.52,black,.16)
        plate(53,53,s*16.9,42,8,.4,oxide,.12)
        mark("VANTA   P8",50,42,16.67*s,5.5,ink)
        for x in range(75,139,11):
            plate(x,17,s*14.8,7,6,3.8,black,.36)
        pin(45,24,s*15.9,2.45)
        plate(17,27,s*16,12,4,3,bronze,.7)
    muzzle(148,46,0,11,titan)
    tube(147,26,0,4,6,black)
    sights(143,60)
    export("pulse")

def revolver():
    reset()
    # Rounded walnut butt and deep, swept backstrap.
    profile=[(-26,35),(16,23),(16,6),(-4,-8),(-8,-23),(-6,-46),(-2,-68),(-6,-77),(-29,-83),(-49,-80),(-54,-73),(-48,-52),(-44,-23),(-37,1),(-23,15)]
    prism(profile,30,black,2.5,segments=3)
    for s in [-1,1]:
        prism([(-20,10),(4,6),(-12,-16),(-11,-44),(-7,-68),(-12,-74),(-37,-77),(-49,-71),(-43,-50),(-38,-19),(-34,-4)],6,wood,2.75,15*s,4)
        tube(-20,-7,18*s,1,6,bronze,2,24)
        pin(-25,-44,18*s,3.5)
        for j in range(12):
            plate(-26,-21-j*3.3,s*18,20,.8,.5,grain,.12,1.7)
    guard()
    prism([(-32,20),(-31,43),(-12,63),(82,62),(92,50),(76,14),(15,10)],27,steel,2)
    prism([(-24,44),(-40,64),(-36,69),(-19,63),(-8,50)],12,black,1.2)
    tube(44,41,0,56,24,black,0,36,.6)
    for x in [18,71]:
        tube(x,41,0,4,24.4,titan,0,36,.24)
    for i in range(8):
        a=i*pi/4
        tube(46,41+16*cos(a),16*sin(a),46,9,steel,0,14,.45)
    prism([(74,60),(201,60),(210,54),(210,32),(196,21),(88,21),(73,34)],26,titan,1.55)
    plate(129,62,0,160,5,14,steel,.65)
    for s in [-1,1]:
        plate(143,34,13.2*s,110,8,1,oxide,.22)
        for j in range(5):
            plate(165+j*8,53,s*13.1,4,7,.75,black,.24,2)
        mark("COILBREAK    R4",117,49,s*13.16,5.7,black)
        pin(-10,39,s*14,5)
        plate(5,42,s*14,13,8,3,bronze,.8,4)
    muzzle(212,46,0,12,steel)
    sights(205,64)
    export("arc")

def rook():
    reset()
    stock(rubber,3);guard()
    prism([(-47,17),(-44,58),(-26,69),(178,69),(198,55),(192,19),(113,14),(111,4),(63,4),(56,16)],36,black,2)
    prism([(-48,37),(-40,66),(-28,70),(82,70),(92,61),(92,38)],38,tan,1.8)
    prism([(63,14),(109,14),(113,-6),(65,-8)],39,oxide,1.35)
    prism([(69,2),(104,2),(111,-73),(116,-96),(76,-96)],26,steel,1.45)
    plate(96,-96,0,45,9,31,black,1.3)
    for s in [-1,1]:
        for i in range(3):
            plate(79+9*i,-51,13.2*s,4.5,70,1.3,oxide,.45,-6)
        plate(145,48,18.1*s,94,29,2,oxide,1.3)
        for j in range(6):
            plate(112+13*j,49,19.2*s,7,18,1,void,.4,4)
        plate(18,58,19*s,78,10,2,black,.85)
        plate(-11,58,21*s,19,7,5,titan,.6)
        mark("ROOK   /   S16",29,45,s*19.13,6.6,void)
        for x in [-29,69]:
            pin(x,45,19.3*s,3.5)
        pin(78,24,18*s,4)
    for x in range(-39,193,9):
        plate(x,72,0,5,6,23,steel,.48)
    for x in range(119,186,9):
        plate(x,18,0,5,5,33,steel,.48)
    plate(17,78,0,50,11,36,black,1.35)
    for s in [-1,1]:
        plate(17,94,16*s,28,29,5,oxide,.9,5)
        pin(8,78,18.4*s,4)
    plate(20,108,0,25,5,35,oxide,1)
    tube(204,48,0,24,13,steel)
    muzzle(216,48,0,15,black)
    export("rook")

def breaker():
    reset()
    stock(wood,-12,True); guard()
    prism([(-30,14),(-33,51),(-9,68),(64,69),(81,57),(82,18),(47,12),(3,11)],45,oxide,2.8)
    for s in [-1,1]:
        tube(146,51,14*s,168,14,steel,0,32,.6)
        muzzle(231,51,14*s,14.6,titan)
        for x in [84,213]:
            tube(x,51,14*s,8,14.45,black,0,28,.25)
        prism([(-22,32),(-15,52),(46,58),(63,46),(48,24),(5,21)],3,bronze,1.15,22.7*s)
        mark("BREAKER   D2",17,39,s*24.35,6,void)
        pin(-10,43,24.7*s,4)
        pin(65,31,23*s,8)
        for i in range(12):
            plate(103+i*8,28,s*20.4,3.8,17,1.4,grain,.46,3)
    prism([(82,36),(207,36),(199,14),(178,10),(92,10),(82,19)],41,wood,2.8,segments=3)
    plate(147,62,0,160,7,10,black,1)
    plate(17,69,0,46,6,12,titan,1)
    tube(225,67,0,6,3,bronze,1,12,.3)
    export("breaker")

def cabinetry():
    reset()
    # Lockable counter and wall of steel mesh. Origin beneath the case.
    plate(0,50,0,1830,100,640,rubber,8)
    plate(0,400,0,1900,640,690,slate,9)
    for s in [-1,1]:
        for x in [-625,0,625]:
            plate(x,416,345*s,595,542,24,oxide,5)
            plate(x,576,362*s,186,22,18,titan,3)
            tube(x+182,579,361*s,16,12,bronze,2)
            for y in range(185,266,20):
                plate(x,y,357*s,350,6,4,black,1)
        plate(0,855,343*s,1890,255,14,rubber,3)
        for x in range(-900,901,150):
            plate(x,853,354*s,6,205,8,steel,1)
    plate(0,723,0,1960,52,744,wood,8)
    plate(0,987,0,1940,38,743,titan,5)
    plate(0,1011,0,1936,13,740,slate,3)
    plate(120,1020,0,640,7,446,rubber,1)
    for x in [-896,896]:
        plate(x,861,0,37,296,714,black,4)
    for x in [-700,735]:
        plate(x,1028,0,222,24,183,black,3)
        plate(x,1101,0,68,143,62,steel,3)
        plate(x,1178,0,243,145,48,oxide,6)
        plate(x,1178,25,213,114,4,void,.7)
        for i in range(3):
            plate(x-30,1206-23*i,28,120,7,3,amber,1)
    export("counter")
    reset()
    plate(0,1400,0,2340,2470,100,slate,10)
    for x in range(-1100,1101,100):
        plate(x,1550,52,18,1900,21,black,1)
    for y in range(700,2400,100):
        plate(0,y,66,2260,7,11,steel,1)
    for y in [520,1020,1520,2020]:
        plate(0,y,137,2320,36,304,black,3)
        plate(0,y,294,2320,22,16,titan,2)
        for x in [-980,-480,0,480,980]:
            plate(x,y+110,108,21,218,100,steel,3)
            plate(x,y+170,177,156,16,67,rubber,3)
    for x in [-1140,1140]:
        plate(x,1400,176,42,2480,332,steel,4)
    plate(0,2600,178,2360,110,356,black,6)
    plate(0,2532,242,2130,24,142,ink,3)
    for i in range(6):
        x=-924+i*370
        for j in range(1+i%2):
            y=2117+157*j
            plate(x,y,150,326,142,207,canvas if i%2 else tan,7)
            plate(x,y+37,150,331,8,213,rubber,1)
            for side in [-1,1]:
                plate(x+side*87,y-4,260,23,51,17,titan,1)
    for x in [-756,0,756]:
        plate(x,375,170,736,286,315,black,3)
        plate(x,375,331,137,29,14,bronze,1)
    export("rack")
    reset()
    # Lockers, ventilated doors and a lit metal valance behind the till.
    plate(0,1540,0,2860,3080,95,slate,6)
    for x in [-1140,-570,0,570,1140]:
        plate(x,1190,68,558,2190,52,oxide,4)
        plate(x,1130,99,502,1850,13,steel,6)
        for y in [382,1930]:
            for j in range(5):
                plate(x,y+j*19,109,278,10,9,black,1)
        plate(x+192,1130,116,61,246,28,black,2)
        plate(x+192,1140,142,22,132,34,titan,3)
        tube(x+192,1042,134,12,13,bronze,2)
        for y in [301,1740]:
            tube(x-273,y,98,131,11,black,1,12)
        plate(x,2164,98,186,58,12,titan,1)
        plate(x,2164,106,146,34,5,canvas,.5)
        plate(x,2890,74,555,322,70,black,3)
        plate(x,2840,117,151,16,24,steel,1)
    plate(0,2495,94,2840,380,104,black,8)
    plate(0,2500,149,2790,322,22,oxide,4)
    for y in [2350,2650]:
        plate(0,y,161,2790,11,12,bronze,1)
    mark("M O R R O W    /    A R M O R Y",0,2500,161,126,ink)
    plate(0,3090,157,2910,99,452,steel,4)
    plate(0,3034,277,2790,22,160,ink,2)
    export("lockers")

def surface():
    # Periodic packed microsurface, R tone / G roughness / BA tangent normal.
    rng=np.random.default_rng(2036)
    size=512
    field=rng.normal(size=(size,size))
    lines=sum(np.roll(field,i,axis=1) for i in range(10))/10
    h=field*.009+lines*.053
    for _ in range(230):
        x,y=rng.integers(size,size=2)
        t=np.arange(rng.integers(3,43))
        h[(y+(t*rng.normal()*.14).astype(int))%size,(x+t)%size]-=rng.uniform(.028,.105)
    img=bpy.data.images.new("Machining",width=size,height=size,alpha=True,float_buffer=False)
    img.colorspace_settings.name="Non-Color"
    img.alpha_mode='CHANNEL_PACKED'
    data=np.stack([.5+h*2.4,.5+h*4+field*.036,.5+np.roll(h,1,1)-h,.5+np.roll(h,1,0)-h],axis=-1)
    img.pixels.foreach_set(np.clip(data,0,1).astype(np.float32).ravel())
    img.file_format='PNG'
    img.filepath_raw=str(OUT/"machining.png")
    img.save()

duty()
revolver()
rook()
breaker()
cabinetry()
surface()
