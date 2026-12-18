"""Foundry Commons concrete pump strip and Switchback deck. Metres, Y up."""
from math import sin, cos, pi
from pathlib import Path
import author_high_street as kit
from author_high_street import start, finish, slab, tube, skin, quad, write_model

out = Path(__file__).resolve().parents[2]/"assets/models/nightgrid/foundry"
out.mkdir(exist_ok=True)
start()
# Concave grip, laminated edge, twin dyed kicks, recessed fasteners.
def section(z):
    w=.119-.060*max(0,(abs(z)-.348)/.088)**2
    return [(w*i/4,.106+.012*(i/4)**2+.053*max(0,(abs(z)-.27)/.166)**1.6,z)
            for i in range(-4,5)]

rows=[section(i*.436/22) for i in range(-22,23)]
def under(row):
    return [(x,y-.016,z) for x,y,z in row]

for a,b in zip(rows,rows[1:]):
    skin(kit.m[10 if .316<abs(a[0][2])<.342 else 13],a,b,(0,1,0))
    skin(kit.m[12],under(a),under(b),(0,-1,0))
    for i,side in [(0,-1),(-1,1)]:
        quad(kit.m[6],a[i],under(a)[i],under(b)[i],b[i],(side,0,0))
for sign in (-1,1):
    row=rows[0 if sign<0 else -1]
    skin(kit.m[6],row,under(row),(0,0,sign))
    z=sign*.252
    slab(3,0,.077,z,.073,.017,.094,.008)
    tube(kit.m[4],(0,.032,z),(0,.082,z),.019,12)
    tube(kit.m[3],(-.108,.034,z),(.108,.034,z),.012,12)
    for side in (-1,1):
        x=side*.091
        tube(kit.m[9],(x-.018,.034,z),(x+.018,.034,z),.034,20)
        tube(kit.m[4],(x-.022,.034,z),(x+.022,.034,z),.015,16)
        for dz in [-.031,.031]:
            tube(kit.m[3],(side*.024,.106,z+dz),(side*.024,.11,z+dz),.005,8)
finish("Switchback")
start()
# Broad entry bevels, two continuous rollovers on the side practice lanes.
def floor(x,z):
    rim=min(1,(20-abs(x))/3,(5-abs(z))/1.55)
    swell=.5*(1+cos(pi*x/3)) if abs(x)<3 else 0
    return -.08+.385*rim+.42*swell*max(0,min(1,(abs(z)-2.5)*1.5))*rim

xs=[-20,-17,-7]+[i*.375 for i in range(-8,9)]+[7,17,20]
zs=[-5,-3.45,-3.18,-2.5,0,2.5,3.18,3.45,5]
for i,x in enumerate(xs[:-1]):
    for j,z in enumerate(zs[:-1]):
        a,b,c,d=[(u,floor(u,v),v) for u,v in
                 [(x,z),(xs[i+1],z),(xs[i+1],zs[j+1]),(x,zs[j+1])]]
        mat=kit.m[3 if j in (1,6) else 1]
        mat.face([a,b,c],(0,1,0))
        mat.face([c,d,a],(0,1,0))
for s in [-1,1]:
    slab(10,0,.305,s*2.39,33,.004,.074)
    for x in [-14,-9,-4,1,6,11,16]:
        slab(9,x,.305,s*2.17,.61,.004,.072)
    for x in [-15,14]:
        slab(9,x,.305,s*1.54,.07,.004,1.51)
finish("PumpStrip")
# Two separate banks by the monument, rolled transition into a coping rail.
start()
for j in range(12):
    x,z=pi*j/24,pi*(j+1)/24
    a,b=[(2.4*sin(t),-.08+1.07*(1-cos(t))) for t in (x,z)]
    def edge(p,s):
        return (p[0],p[1],s*2.37)
    quad(kit.m[1],edge(a,1),edge(b,1),edge(b,-1),edge(a,-1),(-1,1,0))
    for s in [-1,1]:
        quad(kit.m[10],edge(a,s),edge(b,s),edge((b[0],-.08),s),edge((a[0],-.08),s),(0,0,s))
tube(kit.m[3],(2.4,.99,-2.37),(2.4,.99,2.37),.059,16)
slab(3,2.52,-.08,0,.24,1.067,4.74)
finish("Bank")
print(write_model(out,"switchback",kit.parts,kit.MATS,{},"NightGrid / Foundry Commons",binary=True))
