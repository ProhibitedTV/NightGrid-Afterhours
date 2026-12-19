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
# The court sits 155 mm above the street. A single continuous riding skin
# supports both the original lesson gates and the new street lines.
D = .305
start()


def floor(x, z):
    rim = min(1, (20-abs(x))/3, (z+17)/2, (8-z)/2)
    swell = .5*(1+cos(pi*x/3)) if abs(x) < 3 else 0
    track = max(0, min(1, (abs(z)-2.5)/.85, (4.6-abs(z))/1.15))
    return -.08+.385*rim+.42*swell*track


xs = [-20,-17,-12,-8,-4]+[i*.25 for i in range(-12,13)]+[4,8,12,17,20]
zs = [-17,-15,-11,-8,-4.6,-3.45,-3.35,-2.5,0,2.5,3.35,3.45,4.6,6,8]
for x0,x1 in zip(xs,xs[1:]):
    for z0,z1 in zip(zs,zs[1:]):
        a,b,c,d = [(x,floor(x,z),z) for x,z in
                   [(x0,z0),(x1,z0),(x1,z1),(x0,z1)]]
        mat = kit.m[kit.STONE if -15 <= z0 < 4.6 else kit.CANVAS]
        mat.face([a,b,c],(0,1,0))
        mat.face([c,d,a],(0,1,0))
finish("PumpStrip")

# Paired runbacks. Elliptical transitions widen at the toes and end in a
# standing platform behind the coping. Use a return bank on the east side.
start()
for s in (-1,1):
    rows = []
    for j in range(25):
        t = pi*j/48
        x = 12.6+2.48*sin(t)
        y = D+1.13*(1-cos(t)) if s < 0 else D+.92*(.5-.5*cos(pi*sin(t)))
        rows.append((s*x, y, 2.08+.65*(1-sin(t))**2))
    rows.append((s*16.65, rows[-1][1], 2.08))
    for (a,y,w),(b,h,v) in zip(rows,rows[1:]):
        for k in (-1,1):
            u,r = -6.7+k*w, -6.7+k*v
            quad(kit.m[kit.CANVAS],(a,y,u),(b,h,r),(b,.17,r),(a,.17,u),(0,0,k))
        for l,r,m in [(-1,-.91,10),(-.91,.91,1),(.91,1,10)]:
            quad(kit.m[m],(a,y,-6.7+w*l),(a,y,-6.7+w*r),
                 (b,h,-6.7+v*r),(b,h,-6.7+v*l),(-s,1,0))
    x,y,w = rows[-1]
    quad(kit.m[10],(x,y,-6.7-w),(x,y,-6.7+w),(x,.17,-6.7+w),(x,.17,-6.7-w),(s,0,0))
    if s < 0:
        kit.pipe(3,(-15.08,y,-8.78),(-15.08,y,-4.62),r=.034,n=20)
    # Guard at the back of the raised deck.
    for z in [-8.68,-6.7,-4.72]:
        kit.pipe(3,(x,y,z),(x,y+1.04,z),r=.034)
    for h in [.5,1.04]:
        kit.pipe(3,(x,y+h,-8.7),(x,y+h,-4.7),r=.034)
finish("Returns")


def wedge(x0,x1,z0,z1,h0,h1):
    a,b,c,d = (x0,h0,z0),(x0,h0,z1),(x1,h1,z1),(x1,h1,z0)
    quad(kit.m[1],a,b,c,d,(0,1,0))
    for p,q,n in [(a,b,(-1,0,0)),(c,d,(1,0,0)),(b,c,(0,0,1)),(a,d,(0,0,-1))]:
        quad(kit.m[10],p,q,(q[0],.19,q[2]),(p[0],.19,p[2]),n)


start()
# Raised four-set with a roll-in from the west and a parallel bank bypass.
wedge(-15.7,-12.4,-13.9,-9.5,D,D+.60)
wedge(-12.4,-6,-13.9,-9.5,D+.60,D+.60)
wedge(-6,-3.1,-13.9,-11.2,D+.60,D)
for i in range(4):
    x = -6+.44*i
    y = D+.60-.15*i
    slab(1,x+.22,.19,-10.35,.44,y-.19,1.7)
    slab(3,x+.422,y-.015,-10.35,.036,.018,1.7)
# Low manual table with rounded corners and steel angle iron. Separate
# sloping-sided ledge behind it. Leave a clear route around the monument.
slab(1,7.6,D-.024,-6,4.8,.224,1.86,.23,.018)
slab(10,7.6,D+.027,-6,4.815,.059,1.875,.23)
for z in (-6.925,-5.075):
    slab(3,7.6,D+.14,z,4.36,.065,.032,.01)
wedge(4.1,6.6,-13.75,-9.45,D,D+.49)
wedge(6.6,9.6,-13.75,-9.45,D+.49,D+.49)
wedge(9.6,12.1,-13.75,-9.45,D+.49,D)
slab(1,8.1,D+.48,-9.72,3.0,.305,.54,.065,.015)
slab(3,8.1,D+.72,-9.46,2.92,.074,.037,.01)
finish("Street")

# Rail contacts are top-of-steel sockets in the GLB, also used by gameplay.
sockets = {}


def rail(name, a, b, bases):
    sockets[name+"Start"], sockets[name+"End"] = a,b
    start()
    x,y,z = a
    dx,dy = b[0]-x,b[1]-y
    kit.pipe(3,(x,y-.039,z),(b[0],b[1]-.039,z),r=.039,n=20)
    for t,base in bases:
        u,h = x+t*dx, y+t*dy-.039
        kit.pipe(3,(u,base,z),(u,h,z),r=.034,n=12)
        kit.turned(3,u,z,[(base,.103),(base+.016,.103),(base+.034,.05)],12)
        kit.turned(4,u,z,[(base+.038,.036),(base+.088,.036)],12)
    finish(name)


rail("MillBar",(-4.5,D+.36,-6),(1.5,D+.36,-6),[(.06,D),(.5,D),(.94,D)])
rail("FourRail",(-6.24,D+.99,-10.00),(-3.68,D+.35,-10.00),[(.07,D+.6),(.94,D)])
start()
# Saw cuts, inlaid run-up arcs, lane dashes and drainage slots. Visual only.
def line(m, a, b, width, height=.003):
    x,z = a
    u,v = b
    norm = ((u-x)**2+(v-z)**2)**.5
    dx,dz = (z-v)*width/(2*norm),(u-x)*width/(2*norm)
    pts = [(p+s*dx,floor(p,q)+height,q+s*dz)
           for p,q,s in [(x,z,1),(u,v,1),(u,v,-1),(x,z,-1)]]
    kit.m[m].face(pts,(0,1,0))


for x in [-16,-12,-8,-4,4,8,12,16]:
    line(13,(x,-15),(x,6),.014)
for z in [-14.5,-9.2,-4.6,0,4.6]:
    line(13,(-17,z),(17,z),.014)
for side in [-1,1]:
    line(10,(-17,side*2.39),(17,side*2.39),.057,.006)
    for x in [-14,-9,-4,1,6,11,16]:
        line(9,(x-.3,side*2.17),(x+.3,side*2.17),.073,.006)
    for x in [-12.,12.]:
        line(3,(x-1.6,5.54),(x+1.6,5.54),.18)
        for i in range(39):
            a = x-1.52+i*.08
            line(13,(a,5.48),(a,5.6),.038,.006)
for x,sgn in [(-4.5,-1),(1.5,1)]:
    for radius,m in [(1.13,10),(.96,12),(.88,9)]:
        arc = [(x+sgn*radius*cos(i*pi/36),-6+radius*sin(i*pi/36)) for i in range(-18,19)]
        for a,b in zip(arc,arc[1:]):
            line(m,a,b,.125 if m==10 else .048,.007)
    for z in [-6.94,-5.06]:
        line(9,(x,z),(x-3*sgn,z),.034,.006)
finish("Inlays")

# Reclaimed metal ribbons on the existing civic plinth, around a hollow core.
start()
for i in range(7):
    rows=[]
    for j in range(29):
        t=j/28
        ang=i*2*pi/7+3.8*t
        r=.44+1.06*sin(1.4*pi*t)**2
        rows.append([((r+dr)*cos(ang+da),1.93+(5.2+1.65*cos(i*2*pi/7))*t,
                      -13+(r+dr)*sin(ang+da)) for dr,da in ((0,-.17),(.092,-.17),(.092,.17),(0,.17))])
    kit.loft(4 if i%3 else 3,rows)
kit.turned(3,0,-13,[(1.925,1.75),(2.02,1.68),(2.09,1.52)],48)
finish("Crucible")
print(write_model(out,"switchback",kit.parts,kit.MATS,sockets,"NightGrid / Foundry Commons",binary=True))
