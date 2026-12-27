"""Blender 5.3, background. Metres, design coordinates +Y up, storefront faces -Z.
All stock is made here. Mesh groups are material batches local to each shop.
"""
from collections import defaultdict
from pathlib import Path
from math import pi, cos, sin
import bpy
import bmesh
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "assets/models/nightgrid/first_shift"
OUT.mkdir(exist_ok=True)
groups = defaultdict(list)
dark, patina, nickel, brass = "20292c", "42625f", "a4aaa7", "cb904f"
red, cream, black, jade = "8c2419", "edd9b4", "121619", "194944"


def emit(group, color, verts, faces, uv=None):
    groups[group].append((color, [(x, -z, y) for x,y,z in verts], faces, uv))


def stock(group, color, x, y, z, w, h, depth, edge=0):
    m = bmesh.new()
    bmesh.ops.create_cube(m, size=1)
    for v in m.verts:
        a,b,c = v.co
        v.co = (x+a*w, y+b*h, z+c*depth)
    if edge:
        m.normal_update()
        bmesh.ops.bevel(m, geom=list(m.edges), offset=min(edge,w*.4,h*.4,depth*.4),
                         segments=2, affect='EDGES')
    m.verts.index_update()
    emit(group, color, [tuple(v.co) for v in m.verts], [tuple(v.index for v in f.verts) for f in m.faces])
    m.free()


def turn(group, color, x, y, z, profile, n=20, axis='Y'):
    # Outer profile runs from foot to lip, then inwards for hollow vessels.
    vertices, faces = [], []
    for j, (dy,radius) in enumerate(profile):
        for i in range(n):
            a = i*2*pi/n
            dx,dz = cos(a)*radius, sin(a)*radius
            off = (dx,dy,dz) if axis=='Y' else ((dy,-dx,dz) if axis=='X' else (dx,-dz,dy))
            vertices.append((x+off[0],y+off[1],z+off[2]))
            if j:
                k = (j-1)*n+i
                l = (j-1)*n+(i+1)%n
                faces.append((k,k+n,l+n,l))
    last = len(vertices)
    faces += [tuple(range(n)),tuple(reversed(range(last-n,last)))]
    emit(group,color,vertices,faces)


def rod(color, x,y,z,r,h,axis='Y',group="Metal",n=12):
    turn(group,color,x,y,z,[(-h/2,r),(h/2,r)],n,axis)


def plate(index,x,y,z,width,height):
    u,v,w,h = (0,index*256,1536,256) if index<3 else (
        ((index-3)*384,768,384,256) if index<7 else (1536,(index-7)*512,512,512))
    # Looking toward positive Z, world +X is screen left.
    vertices = [(x+(.5-a)*width,y+(.5-b)*height,z) for a,b in ((0,0),(0,1),(1,1),(1,0))]
    uv = [((u+5+a*(w-10))/2048,1-(v+5+b*(h-10))/1024) for a,b in ((0,0),(0,1),(1,1),(1,0))]
    emit("Print","ffffff",vertices,[(0,1,2,3)],uv)


def bake(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for group,parts in groups.items():
        verts, faces, colors, tex = [],[],[],[]
        for color, vv, ff, uv in parts:
            first = len(verts)
            verts.extend(vv)
            colors.extend([tuple((c/255.)**2.2 for c in bytes.fromhex(color)) + (1.,)]*len(vv))
            faces.extend([tuple(first+i for i in f) for f in ff])
            if uv:
                tex.extend(uv)
        mesh = bpy.data.meshes.new(group)
        mesh.from_pydata(verts,[],faces)
        mesh.update()
        attr = mesh.color_attributes.new(name="Paint",type="FLOAT_COLOR",domain="POINT")
        attr.data.foreach_set("color", [v for rgba in colors for v in rgba])
        layer = mesh.uv_layers.new()
        scale = {"Joinery":1.35,"Tile":1.7}.get(group,1.)
        for face in mesh.polygons:
            dim = max(range(3),key=lambda k: abs(face.normal[k]))
            for li in face.loop_indices:
                vi = mesh.loops[li].vertex_index
                a,b,c = verts[vi]
                layer.data[li].uv = tex[vi] if tex else ((b if dim==0 else a)/scale,(b if dim==2 else c)/scale)
        obj = bpy.data.objects.new(group,mesh)
        bpy.context.collection.objects.link(obj)
        print("SURFACE", name,group,len(mesh.loop_triangles))
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")),export_format='GLB',
        export_texcoords=True,export_normals=True,export_materials='NONE',
        export_vertex_color='ACTIVE', export_active_vertex_color_when_no_material=True)
    groups.clear()


def canopy(kind):
    c = [red,jade,dark][kind]
    stock("Metal",dark,0,3.871,-2.161,8.38,.99,.27,.025)
    plate(kind,0,3.871,-2.302,5.75,.93)
    for side in [-1,1]:
        stock("Metal",brass if kind<2 else nickel,side*3.97,3.871,-2.308,.045,.84,.022)
        for y in [3.473,4.27]:
            rod(nickel,side*3.76,y,-2.313,.033,.038,"Z")
    # Sill, folded top weather cap and rear stays anchor the metal sign box.
    for xx in [-3.78,-1.8,0.,1.8,3.78]:
        stock("Metal",dark,xx,3.688,-1.978,.093,.67,.113)
    stock("Metal",brass if kind!=2 else nickel,0,4.381,-2.17,8.43,.053,.398,.013)
    stock("Metal",dark,0,3.32,-.74,8.15,.10,2.99,.028)
    stock("Paint",c,0,3.23,-2.225,8.22,.265,.132,.016)
    for i in range(32):
        stock("Metal",patina if kind==1 else dark,-3.96+i*.255,3.394,-.74,.052,.06,2.98)
    rod(brass if kind!=2 else nickel,0,3.116,-2.305,.018,8.2,"X")
    for x in [-3.78,-1.8,0,1.8,3.78]:
        stock("Metal",dark,x,3.15,-.67,.089,.23,2.9)
        stock("Metal",nickel,x,3.15,-2.13,.108,.24,.09)
    for x in [-3.83,3.83]:
        stock("Metal",dark,x,2.81,.015,.17,.9,.14,.018)
        rod(nickel,x,3.45,-.1,.035,.45)
    for x in [-2.8,-.82,.82,2.8]:
        stock("Metal",dark,x,3.13,-1.02,1.35,.20,.17,.012)
        stock("Light","ffffff",x,3.02,-1.02,1.21,.05,.129,.016)


def cup(x,y,z,r=.078):
    turn("Paint",cream,x,y,z,[(0,.7*r),(.12,r),(.128,.96*r),(.128,.90*r),(.067,.84*r)])
    rod("3a2016",x,y+.097,z,r*.878,.009,group="Paint",n=20)


def bowl(x,y,z,filled=False):
    turn("Paint","f2debc",x,y,z,[(0,.061),(.024,.061),(.052,.092),(.093,.12),
        (.128,.131),(.13,.122),(.096,.111),(.053,.082),(.023,.046)],24)
    rod(jade,x,y+.1,z,.124,.013,group="Paint",n=24)
    if not filled:
        return
    rod("b57a38",x,y+.109,z,.119,.012,group="Paint",n=24)
    rod("f6e5c2",x+.048,y+.118,z,.041,.014,group="Paint")
    rod("e39b28",x+.048,y+.128,z,.021,.012,group="Paint")
    for i in range(12):
        rod("528154",x-.041+.036*cos(7*i),y+.12,z+.067*sin(i),.011,.013,group="Paint",n=6)
    for dx in [-.012,.012]:
        rod("cb9f63",x+dx,y+.138,z-.045,.005,.34,"X","Paint",8)


def lantern(x,depth):
    rod(dark,x,2.98,depth,.016,.37)
    turn("Light","fff2ca",x,2.53,depth,[(-.28,.088),(-.24,.135),(-.14,.165),(.12,.165),(.24,.14),(.28,.088)],24)
    for dy in [-.28,.28]:
        rod(dark,x,2.53+dy,depth,.098,.063,n=24)
    for i in range(-6,7):
        rod(red if abs(i)>3 else brass,x,2.53+i*.032,depth,.167-max(0,abs(i)-4)*.006,.009,n=24)


def moon():
    canopy(0)
    stock("Tile","fde6ce",0,1.78,1.91,8.12,3.09,.16)
    for side in [-1,1]:
        x = 3.91*side
        stock("Paint",jade,x,1.75,.63,.19,3.03,2.60)
        for j in range(5):
            stock("Joinery","ffffff",x-.048+j*.024,1.71,-.683,.016,2.95,.04)
        rod(dark,3.4*side,2.22,1.62,.049,1.88)
        stock("Metal",patina,side*2.25,.74,1.38,2.92,1,.78,.022)
        stock("Metal",nickel,side*2.25,1.25,1.35,3,.07,.87,.01)
        for j in range(6):
            x = side*(1.08+j*.46)
            rod(dark,x,1.48,1.37,.105,.39,group="Paint")
            rod(brass,x,1.68,1.37,.109,.047)
            rod("dab486",x,1.49,1.37,.107,.125,group="Paint")
        lantern(side*3.01,-1.65)
        # Cloth returns strung below the rain hood.
        rod(brass,side*2.44,3.01,-1.935,.021,2.53,"X")
        for j in range(5):
            x=side*(1.47+j*.49)
            stock("Paint",red,x,2.815,-1.933,.477,.395,.028,.012)
            stock("Paint",cream,x,2.669,-1.952,.478,.017,.014)
            rod(cream,x,2.828,-1.957,.094,.015,"Z","Paint",24)
            rod(red,x+.021,2.841,-1.969,.077,.015,"Z","Paint",24)
        stock("Metal",dark,side*2.4,2.19,1.68,2.25,.105,.34,.014)
        for j in range(6):
            for k in range(3):
                bowl(side*(1.54+.329*j),2.245+k*.051,1.61)
    stock("Metal",nickel,0,2.85,1.30,2.44,.48,1.04,.05)
    for i in range(16):
        stock("Metal",dark,(i-7.5)*.126,2.79,.78,.073,.22,.038,.006)
    stock("Paint",jade,0,.72,-.604,7.04,.964,.72,.028)
    stock("Metal",dark,0,.33,-.988,7.015,.19,.07)
    stock("Joinery","fff4db",0,1.22,-.663,7.24,.118,1.02,.025)
    for j in range(50):
        stock("Joinery","e1bc81",(j-24.5)*.138,.793,-.98,.059,.71,.058,.007)
    rod(brass,0,1.13,-1.035,.021,7.0,"X")
    stock("Paint",black,-.1,.825,-1.042,1.015,.61,.051,.019)
    plate(3,-.10,.825,-1.071,.9,.55)
    stock("Joinery","ffffff",2.15,1.812,-.87,1.035,1.055,.087,.016)
    plate(7,2.15,1.812,-.916,.976,.98)
    for i in range(3):
        x = -2.69+i*.555
        turn("Metal",nickel,x,1.28,-.58,[(0,.17),(.045,.204),(.335,.204),(.36,.219),(.37,.199),(.14,.19)],24)
        rod("382418",x,1.589,-.58,.198,.017,group="Paint",n=24)
        for side in [-1,1]:
            stock("Metal",dark,x+.225*side,1.534,-.58,.071,.039,.112,.016)
        for j in range(4):
            rod(brass,x+.058*sin(j*3.8),1.62,-.58+.065*cos(j*3.8),.015,.021,group="Paint")
    for i in range(3):
        bowl(.06+i*.383,1.281,-.864,True)
    for x in [1.51,-.63,2.939]:
        rod(dark,x,1.413,-.61,.084,.265,n=20)
        for j in range(8):
            rod("c89960",x+.053*sin(j),1.635,-.61+.052*cos(j),.006,.328,group="Paint",n=7)
        for j in range(2):
            xx=x+j*.134
            rod("832919" if j else "512617",xx,1.386,-.92,.052,.21,group="Paint")
            rod(brass,xx,1.509,-.92,.031,.042)
    stock("Metal",black,-.892,1.342,-.884,.414,.111,.319,.027)
    stock("Metal",dark,-.892,1.534,-.762,.373,.34,.052,.019)
    stock("Light","89e3de",-.892,1.572,-.798,.254,.056,.026)
    # Close the opening during off hours without changing the physical threshold.
    for j in range(19):
        stock("Shutter","455451",0,1.324+j*.089,-1.227,7.62,.088,.051,.009)
    stock("Shutter",dark,0,1.246,-1.226,7.66,.074,.069)
    bake("moon")


def freight():
    canopy(2)
    # Two weather-sealed cargo bays flank the existing clear central door.
    for side in [-1,1]:
        x = side*2.67
        stock("Metal",dark,x,1.66,.016,2.42,2.82,.18)
        for j in range(20):
            stock("Metal",patina,x,.34+j*.133,-.086,2.30,.124,.06,.021)
        for dx in [-1.109,1.109]:
            stock("Metal",dark,x+dx,1.68,-.131,.11,2.86,.11)
        for dx in [-.86,.86]:
            xx = x+dx
            rod(black,xx,.32,-1.69,.183,.14)
            rod("daa137",xx,.72,-1.69,.106,.92,n=20)
            for y in [.77,1.03]:
                rod(black,xx,y,-1.69,.109,.106,n=20)
        for dz in [-.655,-1.332]:
            stock("Joinery","ffffff",x,.321,dz,1.46,.142,.126)
        for j in range(6):
            stock("Joinery","ffffff",x,.425,-.525-j*.19,1.46,.064,.166)
        for j in range(2 if side<0 else 1):
            y=.457+j*.65
            stock("Paint","9b7c5e" if j else "c59c65",x,y+.318,-.986,1.30,.64,.874,.025)
            for dx in [-.46,.46]:
                stock("Paint",jade,x+dx,y+.324,-.986,.047,.649,.9)
            plate(5,x,y+.34,-1.428,.424,.279)
        plate(5 if side<0 else 4,x,2.412,-.124,1.045,.672)
    stock("Metal",dark,-1.218,.676,-.396,.177,.862,.151,.02)
    stock("Metal",dark,-1.218,1.57,-.396,.47,1.057,.574,.04)
    plate(4,-1.218,1.766,-.697,.413,.303)
    stock("Light","bceaf1",-1.218,1.45,-.69,.27,.123,.022)
    bake("freight")


def coffee():
    canopy(1)
    for side in [-1,1]:
        x = side*2.93
        lantern(side*2.71,-1.2)
        stock("Joinery","ffffff",x,.788,-.611,1.70,1.087,.638,.019)
        stock("Metal",brass,x,1.356,-.61,1.804,.045,.756,.009)
        for j in range(13):
            stock("Metal",dark,x+(j-6)*.121,.765,-.947,.024,.924,.036)
        if side < 0:
            for j in range(4):
                xx=x+(j-1.5)*.34
                stock("Paint","744336",xx,1.58,-.68,.30,.389,.24,.032)
                plate(6,xx,1.59,-.806,.271,.179)
        else:
            stock("Joinery","ffffff",x,1.93,-.70,1.055,1.103,.09,.012)
            plate(8,x,1.93,-.75,1,1)
        for j in range(3):
            cup(x-.31+j*.29,1.38,-.857)
    bake("coffee")


def bar():
    for side in [-1,1]:
        x=side*1.467
        for dx in [-.3,0,.3]:
            cup(x+dx,.0,.191)
        for j in range(2):
            xx=x+(j-.5)*.44
            turn("Metal",brass,xx,0,-.139,[(0,.083),(.045,.125),(.329,.123),(.354,.097)])
            rod(black,xx,.368,-.139,.112,.054)
            rod(nickel,xx,.412,-.139,.026,.05)
    bake("bar")


moon()
coffee()
freight()
bar()
