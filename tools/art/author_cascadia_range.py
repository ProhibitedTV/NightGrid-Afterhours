"""Blender 5.3 background authoring. Dimensions in metres, Y up at export.
All geometry, bark UVs, needle coverage and fracture relief are original.
Bake with --factory-startup --python-exit-code 1 --python tools/art/author_cascadia_range.py
"""
import hashlib
import json
from math import cos, sin, pi, tau
from pathlib import Path
import random
import struct
import zlib

import bpy
import numpy as np
from mathutils import Vector as V

bpy.ops.wm.read_factory_settings(use_empty=True)
out=Path(__file__).resolve().parents[2]/'assets/models/cascadia/range'
out.mkdir(exist_ok=True)
rng=random.Random(17832)
uniform=rng.uniform
mats={}
report={}
up=V((0,1,0))
verts=[]
faces=[]
st=[]
ids=[]


def png(name, pixels):
    def chunk(tag, content):
        return struct.pack(">I",len(content))+tag+content+struct.pack(">I",zlib.crc32(tag+content))
    h,w=pixels.shape[:2]
    raw=b"".join(b"\0"+row.tobytes() for row in pixels)
    data=chunk(b"IHDR",struct.pack(">2I5B",w,h,8,0 if pixels.ndim==2 else 2,0,0,0))
    (out/name).write_bytes(b"\x89PNG\r\n\x1a\n"+data+chunk(b"IDAT",zlib.compress(raw,9))+chunk(b"IEND",b""))


def needle_bake():
    # Coverage of a single branching spray. The stem runs from the bottom
    # of the UV island to the tip. Never use the broadleaf atlas as needles.
    img=np.zeros((1024,1024),"u1")
    def pen(p,q,r):
        n=max(abs(q-p))
        steps=np.linspace(p,q,int(n+2)).astype(int)
        x,y=steps.T
        for i in range(-r,r+1):
            for j in range(-r,r+1):
                img[(1023-y+j).clip(0,1023),(x+i).clip(0,1023)]=255
    for sign in (-1,1):
        for i in range(18):
            start=np.array([512.,16+i*52])
            reach=uniform(.57,1.)*(1-i/20)**.71
            end=start+np.array([sign*433,245])*reach
            pen(start,end,3)
            for k in range(19):
                root=start+(end-start)*(k/19)
                b=root+np.array([sign*uniform(12,66),(-1)**k*uniform(21,64)+18])*reach
                pen(root,b,2)
                for j in range(9):
                    u=root+(b-root)*j/9
                    pen(u,u+np.array([uniform(-11,12)+sign*7,uniform(-9,23)]),2)
    pen(np.array([512.,0]),np.array([512.,1015]),5)
    png("needle.png",img.reshape(512,2,512,2).mean(axis=(1,3)).astype("u1"))


def fault_bake():
    # Height-to-tangent normal bake of a tiled 2 m bedding sample.
    y,x=np.mgrid[:1024,:1024]*(tau/1024)
    h=np.zeros_like(x)
    for i in range(65):
        k=rng.randint(2,96)
        h+=np.sin(k*y+rng.randint(-9,9)*x+uniform(0,tau))*.006/k
    h-=.005*np.exp(-30*(np.sin(4*y+.26*np.sin(x)+.12*np.sin(4*x))**2))
    s,t=[(np.roll(h,1,i)-np.roll(h,-1,i))*256 for i in (1,0)]
    n=np.stack([s,-t,np.ones_like(s)],-1)
    n/=np.linalg.norm(n,axis=-1,keepdims=True)
    png("bedding.png",np.rint(n*127.5+127.5).astype("u1"))


def face(mat,points,uv=None):
    index=len(verts)
    verts.extend((p[0],-p[2],p[1]) for p in points)
    faces.append(tuple(range(index,index+len(points))))
    st.extend(uv or [(0,0),(1,0),(1,1),(0,1)][:len(points)])
    ids.append(mat)


def sweep(mat,path,radii,sides=7,ratio=1.):
    axis=(path[-1]-path[0]).normalized()
    a=axis.cross(up if abs(axis.y)<.9 else V((0,0,1))).normalized()
    b=axis.cross(a)
    dist=0.
    for i,(p,radius) in enumerate(zip(path,radii)):
        band=[p+radius*(a*cos(tau*j/sides)+b*sin(tau*j/sides)*ratio)
              *(1+.066*cos(j*2.51+i*.17)) for j in range(sides)]
        if i:
            height=dist+(p-path[i-1]).length
            for j in range(sides):
                k=(j+1)%sides
                u=j/sides*max(1.,tau*radii[0]*.54)
                v=(j+1)/sides*max(1.,tau*radii[0]*.54)
                face(mat,[old[j],old[k],band[k],band[j]],[(u,dist),(v,dist),(v,height),(u,height)])
            dist=height
        if i==0 or i==len(path)-1:
            for j in range(sides):
                k=(j+1)%sides
                face(mat,[p,band[j],band[k]] if i else [p,band[k],band[j]])
        old=band


def pack(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    keys=list(dict.fromkeys(ids))
    for key in keys:
        if key not in mats:
            mats[key]=bpy.data.materials.new(key)
        mesh.materials.append(mats[key])
    uv=mesh.uv_layers.new()
    for poly,id_ in zip(mesh.polygons,ids):
        poly.material_index=keys.index(id_)
        for slot in poly.loop_indices:
            uv.data[slot].uv=st[mesh.loops[slot].vertex_index]
    mesh.update()
    dims=np.ptp(np.array(verts),axis=0)
    report[name]=dict(triangles=sum(len(f)-2 for f in faces),
                      extent_xyz_m=dims[[0,2,1]].round(3).tolist(),finishes=keys)
    verts.clear()
    faces.clear()
    st.clear()
    ids.clear()


def grove(red):
    # Two different allometries, lower dead limbs and basal buttressing.
    H=36. if red else 22.
    R=.82 if red else .39
    def spine(t):
        return V((.21*sin(t*5),t*H,.32*t*t))
    sweep("Bark",[spine(t) for t in (0,.026,.15,.43,.71,.89,1.)],
          [R*k for k in (1.61,1.18,1.,.8,.53,.29,.042)],12 if red else 9)
    for j in range(6):
        d=V((cos(j*1.05),0,sin(j*1.05)))
        sweep("Bark",[up*R*2,d*R*1.32+up*R*.54,d*R*2.33-up*.24],[R*.52,R*.44,.051],5)
    count=55 if red else 48
    for j in range(count):
        t=(.31 if red else .16)+(.675 if red else .827)*j/count
        a=j*2.39996+uniform(-.27,.27)
        d=V((cos(a),0,sin(a)))
        normal=d.cross(up)
        start=spine(t)
        l=(4.42 if red else 3.63)*uniform(.65,1.21)*(1.-t**(3 if red else 1.68))**.73+.31
        shoulder=start+d*l*.61-up*l*.17
        tip=start+d*l-up*l*(.053 if red else .34)
        sweep("Bark",[start,shoulder,tip],[.104,.053,.014],4)
        for k in [-1,1]:
            for u in (0.,.45):
                root=start.lerp(shoulder,u)
                end=tip+normal*(k*l*(.14+u*.55))+up*(l*.04)
                drape=normal*k*.32-up*.95 if u else normal*k*.94+up*.36
                w=drape*l*(.41 if red else .49)
                face("Needles",[root-w*.46,root+w*.46,end+w,end-w])
    pack("Redwood" if red else "Douglas")


def reed():
    for i in range(23):
        a=uniform(0,tau)
        d=V((cos(a),0,sin(a)))
        p=d*uniform(.02,.53)
        reach=uniform(.63,1.76)
        tangent=d.cross(up)*uniform(.013,.03)
        knee=p+up*reach*.62+d*.094
        tip=p+up*reach+d*uniform(.14,.51)
        face("Rush",[p-tangent,p+tangent,knee+tangent,knee-tangent])
        face("Rush",[knee-tangent,knee+tangent,tip])
        if i%6==0:
            sweep("Seed",[tip-up*.15,tip,tip+up*.028],[.012,.023,.004],4)
    pack("Sedge")


def drift():
    sweep("Bark",[V((-2.8,.16,0)),V((-1,.26,.21)),V((1,.21,.16)),V((2.5,.22,.1))],
          [.34,.24,.19,.13],9)
    for i in range(8):
        d=V((0,cos(i*.78),sin(i*.78)))
        base=V((-2.63,.18,0))
        sweep("Bark",[base,base+d*.45,base+d*uniform(.6,1.19)+V((-.58,-.14,.12))],[.124,.064,.014],5)
    for s in (-1,1):
        sweep("Bark",[V((s*.87,.26,.16)),V((s*1.27,.59,s*.19))],[.08,.035],5)
    pack("Windthrow")


def promontory():
    # Broken sandstone buttress. Bedding dips through three jointed blocks.
    for off,stretch,rise,phase in [(-3.85,.81,.78,.1),(.0,1.,1.,.72),(4.14,.78,.63,1.2)]:
        old=None
        for k,(height,width) in enumerate([(-4,1.18),(.25,1.),(.94,.88),(1.31,1.07),
                (2.78,1.02),(2.97,.93),(3.17,1.02),(4.3,.96),(5.3,.74),(5.7,.57)]):
            band=[]
            for j in range(16):
                t=tau*j/16
                u=cos(t)
                v=sin(t)
                lip=width*(1.+.102*cos(t*5+phase)+.045*sin(t*7+k*.36))
                x=off+3.23*stretch*lip*np.sign(u)*abs(u)**.65
                z=3.19*lip*np.sign(v)*abs(v)**.74
                y=height*rise+.087*x+.045*z+.19*sin(t*4.32+phase)+.105*sin(x*1.7+height*1.31)
                band.append(V((x,y,z)))
            if old:
                for j in range(16):
                    n=(j+1)%16
                    pts=[old[j],band[j],band[n],old[n]]
                    face("Bedrock",pts,[(j*.52,pts[0].y*.42),(j*.52,pts[1].y*.42),
                        ((j+1)*.52,pts[2].y*.42),((j+1)*.52,pts[3].y*.42)])
            if k in (0,9):
                center=V((off,height*rise+.087*off,0))
                for j in range(16):
                    pts=[center,band[j],band[(j+1)%16]]
                    if k: pts.reverse()
                    face("Bedrock",pts,[(v.x*.35,v.z*.35) for v in pts])
            old=band
    pack("Bedding")


def culvert():
    # Open pipe with flared lip and a recessed trash screen along local +Z.
    for i in range(20):
        def rib(j,r,z):
            a=j*tau/20
            return V((cos(a)*r,.34+sin(a)*r,z))
        rings=[(.335,-1.5),(.335,.14),(.379,.18),(.379,.29),(.277,.29),(.26,.16),(.26,-1.5)]
        for a,b in zip(rings,rings[1:]):
            face("Cement",[rib(i,*a),rib(i+1,*a),rib(i+1,*b),rib(i,*b)])
    for i in range(-2,3):
        sweep("Iron",[V((i*.087,.094,.22)),V((i*.087,.595,.22))],[.014,.014],6)
    pack("Outlet")


needle_bake()
fault_bake()
grove(True)
grove(False)
reed()
drift()
promontory()
culvert()
bpy.ops.export_scene.gltf(filepath=str(out/"range.glb"), export_format="GLB",
                          export_texcoords=True, export_normals=True, export_tangents=True)
manifest=dict(source="tools/art/author_cascadia_range.py",blender=bpy.app.version_string,
              author="Original NightGrid regional geometry and bakes",meshes=report,
              coverage="512x512",tangent_normal="1024x1024",
              hashes={k:hashlib.sha256((out/k).read_bytes()).hexdigest()
                      for k in ("range.glb","bedding.png","needle.png")})
(out/"SOURCE.json").write_text(json.dumps(manifest,indent=2)+"\n")
print(report)
