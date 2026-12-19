"""Bake coastal terrain from the actual Godot graph. Python 3.11, NumPy 2.4.
No second settlement list, hand-entered road graph or per-frame scatter.
"""
from pathlib import Path
import json, math, struct, zlib
from collections import defaultdict,Counter
import numpy as np
from cascadia_processes import relief, subdivide, coast_profile

ROOT=Path(__file__).resolve().parents[2]
source=json.loads((ROOT/'qa-output/cascadia/survey.json').read_text())
OUT=ROOT/'assets/models/cascadia/relief.bin'
STEP=7.5
N=32
TILE=N*STEP
X0,Z0=-1440,-4320
X=np.arange(X0,7921,STEP,dtype='f')
Z=np.arange(Z0,7441,STEP,dtype='f')
x,z=np.meshgrid(X,Z)
rng=np.random.default_rng(4201337)
sites=source['sites']
def smooth(a,b,v):
    s=np.clip((v-a)/(b-a),0,1)
    return s*s*(3-2*s)
def noise(scale):
    u,v=(x-X0)/scale,(z-Z0)/scale
    a,b=u.astype('i'),v.astype('i')
    f=rng.uniform(-1,1,(b.max()+2,a.max()+2)).astype('f')
    u=smooth(0,1,u-a);v=smooth(0,1,v-b)
    return ((f[b,a]*(1-u)+f[b,a+1]*u)*(1-v)+(f[b+1,a]*(1-u)+f[b+1,a+1]*u)*v).astype('f')
def window(cx,cz,rad):
    return np.s_[max(0,int((cz-rad-Z0)/STEP)):int((cz+rad-Z0)/STEP)+2,
                 max(0,int((cx-rad-X0)/STEP)):int((cx+rad-X0)/STEP)+2]

# Start at the live graph's shoreline. Protect the permanent Morrow
# foundation, occupied corridors and the existing crane piers.
dry=np.zeros_like(x,bool)
for shape in source['shores']:
    for j,zz in enumerate(Z):
        edges=sorted(a[0]+(b[0]-a[0])*(zz-a[1])/(b[1]-a[1])
            for a,b in zip(shape,shape[1:]+shape[:1]) if (a[1]<=zz<b[1] or b[1]<=zz<a[1]))
        for a,b in zip(edges[::2],edges[1::2]):
            dry[j]|=(X>=a)&(X<=b)
dry&=(np.maximum(abs(x),abs(z))>=245)
# Distance, grade and road class from the nearest surveyed segment.
dist=np.full_like(x,1800); deck=np.zeros_like(x);corridor=np.full_like(x,-1)
for num,road in enumerate(source['roads']):
    path=np.array(road['points'])
    for i in range(0,len(path)-1,8):
        a,b=path[i],path[min(i+8,len(path)-1)]
        dx,dy,dz=b-a
        s=window(a[0],a[2],225)
        xx,zz=x[s]-a[0],z[s]-a[2]
        u=np.clip((xx*dx+zz*dz)/(dx*dx+dz*dz),0,1)
        distance=np.hypot(xx-dx*u,zz-dz*u)
        mask=distance<dist[s]
        deck[s][mask]=(a[1]+dy*u)[mask]
        dist[s][mask]=distance[mask]
        corridor[s][mask]=num

# Long folded ridges, stone cuttings and sheltered pockets. Preserve each
# original summit as a measured point without the old straight cone faces.
broad,fold,stone,micro=(noise(size) for size in (175,65,24,10))
dry=coast_profile(dry,x,z,dist,sites,source['hills'],broad,fold,stone)
depth=np.zeros_like(x)
interior=dry.copy()
for i in range(8):
    depth+=interior*STEP
    interior[1:-1,1:-1] &= (interior[1:-1,:-2]&interior[1:-1,2:]&interior[:-2,1:-1]&interior[2:,1:-1])

profile=.48*broad+.32*fold+.15*stone+.05*micro
h=np.maximum(.0,profile+.46)**1.6*32
h*=smooth(0,170,dist)*smooth(0,50,depth)
# Reed flats by Saltmere; dry inland spurs and fir-covered northern slopes.
sx,sz=sites['saltmere']
marsh=1-smooth(520,1350,np.hypot(x-sx,z-sz))
h=h*(1-.98*marsh)+marsh*(profile+.08)
h*=1+smooth(-1500,-2700,z)*1.15+smooth(4200,5400,x)*.7
h+=np.maximum(0,fold+.3)*smooth(18,45,dist)*np.where(z<-1200,22,9)*(1-marsh)
for i,(cx,cy,cz) in enumerate(source['hills']):
    r=109 if i < len(source["hills"])-12 else 154
    s=window(cx,cz,r*2.4)
    dx=x[s]-cx;dz=z[s]-cz
    # Elongate crest along strata, warp its flanks around tributaries.
    run=dx*.82+dz*.573
    across=dz*.82-dx*.573
    radius=np.hypot(run*.69,across*1.07)
    warp=(fold[s]*.32+stone[s]*.13+micro[s]*.054)*smooth(6,70,radius)
    crown=cy*(1-smooth(3,r*1.12,radius*(1+warp)))
    h[s]=np.maximum(h[s],crown)
# Dune and rock relief rises outside the deck. Bank grade follows the
# road on land, staying below both shoulders even at the steepest bend.
h=np.where(dry,(h+.25)*smooth(0,34,depth)-.63,-3.8)
base=deck-.68+stone*.27
cut=smooth(11,50,dist)
h=np.where(dry&(dist<50),base*(1-cut)+h*cut,h)
# Saltmere: shallow tidal creeks parallel to the levee, with sinuous
# channels running through cordgrass flats. Keep the roadway on dry fill.
creek=np.abs(x-sx-67-31*np.sin((z-sz)*.018)-13*fold)
western=np.abs(x-sx+81-27*np.sin((z-sz)*.027)-16*fold)
channel=1-smooth(7,31,np.minimum(creek,western))
wetland=marsh*smooth(16,33,dist)*smooth(82,140,np.hypot(x-sx,z-sz))
flat=-.40+.42*profile-channel*2.1
h=np.where(dry& (h<3),h*(1-wetland)+flat*wetland,h)
# Protect freight aprons and all existing building foundations.
yard=np.zeros_like(h)
for key,(cx,cz) in sites.items():
    if key=='morrow-bay':continue
    dx=x-cx;dz=z-cz
    pad=np.maximum(abs(dx),abs(dz))
    envelope=1-smooth(55,102,pad)
    if key=='ironhaven':
        envelope=np.maximum(envelope,1-smooth(0,50,np.maximum(np.maximum(-dx-158,dx-98),abs(dz)-62)))
        yard=np.maximum(yard,envelope)
    h=np.where(dry,h*(1-envelope)-.55*envelope,h)
# Reassert the exact crest at sample vertices around each pinned survey point.
for cx,cy,cz in source['hills']:
    s=window(cx,cz,35)
    influence=1-smooth(6,31,np.hypot(x[s]-cx,z[s]-cz))
    h[s]=h[s]*(1-influence)+cy*influence
# Low relief and stone toes instead of a razor-straight coast.
h=np.where((depth==STEP)&(dist>16),h+stone*.65,h)
h,ecology,talus,tideline=relief(h,x,z,dry,sites,source['hills'],dist,deck,yard,fold,stone,micro)
print("LANDFORMS",h.min(),h.max(),flush=True)
gz,gx=np.gradient(h,STEP)
slope=np.hypot(gx,gz)
# packed heights, gradients, vegetation/industrial weight; world metre UVs in shader.
cover=np.clip(.56+.47*profile+.14*stone+.22*smooth(-1200,-2800,z)-.20*marsh,0,1)
cover*=smooth(-1.25,.14,h)*smooth(5,16,dist)
cover+=.11*marsh+.09*stone
cover*=1-yard
cover=np.where(marsh>.5,np.maximum(cover,.59+.28*fold+.13*stone),cover)
cover*=1-smooth(.35,1.13,slope)
cover=np.clip(cover,0,1)
baked=np.empty(x.shape,dtype=[('y','<i2'),('dx','i1'),('dz','i1'),('grass','u1'),('yard','u1')])
baked['y']=np.rint(h*100)
baked['dx']=np.rint(np.clip(gx,-3,3)*40)
baked['dz']=np.rint(np.clip(gz,-3,3)*40)
baked['grass']=np.rint(cover*255)
baked['yard']=np.rint(yard*255)
# Fine tiles share all original vertices. A linear midpoint on each
# outer edge joins the neighbouring coarse tile exactly.
tiles=[]
detail={}
reserve=np.zeros_like(dry)
for cx,cz in sites.values():
    reserve|=np.hypot(x-cx,z-cz)<335
for index,t in [(0,.084),(0,.811),(1,.82),(2,.904),(3,.36),(4,.77),(5,.36),(6,.36),(7,.42)]:
    pts=source["roads"][index]["points"]
    cx,_,cz=pts[round(t*(len(pts)-1))]
    reserve|=np.hypot(x-cx,z-cz)<145
for j in range(0,len(Z)-1,N):
    for i in range(0,len(X)-1,N):
        s=np.s_[j:j+N+1,i:i+N+1]
        if h[s].max()<-1.15:continue
        patch=baked[s]
        if reserve[s].any() and (dist[s]<82).any() and (h[s]>1).any():
            patch=subdivide(patch,STEP,tideline[s],dist[s],talus[s])
            detail[(i//N,j//N)]=patch["y"].astype("f")*.005
        tiles.append(struct.pack('<2fB',X[i],Z[j],len(patch))+patch.tobytes())
print("DETAIL",len(detail),flush=True)

# The two triangles use the SW–NE diagonal as in the runtime terrain mesh.
def sample(xx,zz):
    u=(xx-X0)/STEP;v=(zz-Z0)/STEP;i,j=int(u),int(v)
    local=detail.get((i//N,j//N))
    if local is not None:
        u=(u-i//N*N)*2;v=(v-j//N*N)*2
        i,j=min(int(u),63),min(int(v),63)
    else:
        local=h
    u-=i;v-=j
    if u+v<1:return local[j,i]*(1-u-v)+local[j,i+1]*u+local[j+1,i]*v
    return local[j+1,i+1]*(u+v-1)+local[j,i+1]*(1-v)+local[j+1,i]*(1-u)

# The same transforms are uploaded in small spatial batches. Grouping is
# deterministic and has no effect on the city random stream.
groups=defaultdict(list)
def place(kind,xx,zz,width,height,sink,yaw):
    y=sample(xx,zz)-sink
    c=math.cos(yaw)*width;s=math.sin(yaw)*width
    if kind in (5,6):
        # Set rock beds into the local grade. Conform the large slabs
        # to the slope rather than leaving one edge hanging above a hillside.
        reach=width*3.8 if kind==6 else width*.37
        gx0=(sample(xx+reach,zz)-sample(xx-reach,zz))/(2*reach)
        gz0=(sample(xx,zz+reach)-sample(xx,zz-reach))/(2*reach)
        y-=reach*.08
        # A scan is an open bed, not a closed boulder. On a convex or
        # broken crest, the tangent at its centre can leave its perimeter
        # suspended. Check the whole projected footprint and seat its edges.
        if kind==6:
            if math.hypot(gx0,gz0)>.58:
                return
            clearance=0.
            for u in (-5,-2.5,0,2.5,5):
                for v in (-6,-3,0,3,5.5):
                    dx=c*u+s*v
                    dz=-s*u+c*v
                    clearance=max(clearance,y+dx*gx0+dz*gz0-sample(xx+dx,zz+dz))
            if clearance>height*.38:
                return
            y-=clearance+.09
        elif math.hypot(gx0,gz0)>.85:
            # Seat a closed boulder deeper instead of stretching it upright.
            y-=width*.13
            length=math.hypot(gx0,gz0)
            gx0*=.85/length
            gz0*=.85/length
    else:
        gx0=gz0=0.
    block=72 if kind in (14,15,17,18) else 96 if kind in (0,1,2,3,4,5,6,7,11) else 168
    key=(kind,math.floor(xx/block),math.floor(zz/block))
    if kind not in (5,6,14,16) and y+sink < -1.: return
    if kind==14 and (y+sink < -1.32 or (height>.34 and y+sink>1.15)):return
    groups[key].append([c,0,s,xx,gx0*c-gz0*s,height,gx0*s+gz0*c,y,-s,0,c,zz])
uni=rng.uniform
# Growth follows the high water line and cuts. Leave openings in wind-exposed
# places and keep the active channel free of trees.
near=dist<170
for j,i in zip(*np.nonzero(dry&near&(dist>=15)&(yard<.25))):
    xx,zz=X[i],Z[j]
    d=dist[j,i];level=h[j,i];steep=slope[j,i];green=cover[j,i]
    if level<-.96 or (abs(xx)<258 and abs(zz)<258): continue
    if any(abs(xx-cx)<39 and abs(zz-cz)<39 for cx,cz in sites.values()):continue
    if abs(xx-sx)<64 and abs(zz-sz)<58: continue
    north=zz<-1500
    fen=marsh[j,i]>.55
    if fen and d<88 and level<.7:
        if uni()<.41:
            for k in range(9):
                size=uni(2.8,5.6)
                place(0,xx+uni(-2.7,2.7),zz+uni(-2,2),size*1.45,size,.055,uni(0,6.28))
            place(11,xx,zz,5,4,.18,uni(0,6.28))
        continue
    if depth[j,i]<=STEP*2.0 or steep>.62:
        if uni()<.39:
            size=uni(2.3,7)
            place(5,xx,zz,size,size*uni(.85,1.65),size*.23,uni(0,6.28))
        if d>26 and uni()<.13:
            place(6,xx,zz,uni(.88,2.1),uni(1.8,5.6),.65,uni(0,6.28))
        continue
    if d<69 and uni()<.31 and level>-.96:
        # Grass and scrub grow in patches against stone shoulders.
        if uni()<.48:
            size=uni(.95,2.85)
            place(5,xx,zz,size,size,.13*size,uni(0,6.28))
        if uni()<.72:
            size=uni(2,5.2)
            place(int(rng.choice([3,4])),xx,zz,size*1.4,size,.11,uni(0,6.28))
            for _ in range(3):
                width=uni(4.8,9.1)
                place(11,xx+uni(-2,2),zz+uni(-2,2),width,width*.83,.13,uni(0,6.28))
        species=int(rng.choice([0,1,2],p=[.47,.46,.07]))
        for _ in range(9 if fen else 5):
            size=uni(1.7,3.6)
            place(species,xx+uni(-2.9,2.9),zz+uni(-2.9,2.9),size*1.4,size,.06,uni(0,6.28))
    if d<100 and uni()<.08 and green<.42:
        place(6,xx,zz,uni(.5,1.3),uni(1,2.9),.28,uni(0,6.28))
    # Sheltered timber, exposed headlands and sparse salt marsh have different
    # overstory. Place low-count detailed fir models among lighter silhouettes.
    density=(.78 if north else .53)*green*(.09 if fen else 1)
    if d<20 or level<-.6 or uni()>density:continue
    xx+=uni(-2.4,2.4);zz+=uni(-2.4,2.4)
    if (north or xx>4300 or zz<800) and uni()<(.24 if north else .10):
        size=uni(6.3,14.3) if north else uni(4,9.3)
        place(7,xx,zz,size*.85,size,.42,uni(0,6.28))
    else:
        kind=8 if north and uni()<.12 else 9
        size=uni(1.25,2.88)
        place(kind,xx,zz,size,size*(1.52 if north else 1.12),.33,uni(0,6.28))
# Dark scrub toes and stone seams follow the lapped coast. A second,
# lower belt reads from the car at the base of the headlands.
for j,i in zip(*np.nonzero(dry & (depth<=22.5) & (dist<160) & (dist>20) & (h>-.94))):
    xx,zz=X[i],Z[j]
    if abs(xx)<260 and abs(zz)<260: continue
    for _ in range(4):
        t=uni(1.2,3.7)
        place(5,xx+uni(-3,3),zz+uni(-3,3),t,t*1.45,t*.20,uni(0,6.28))
    place(11,xx,zz,9,7,.22,uni(0,6.28))
# Narrow drifts break up the long bare verges, outside the safety wall.
for road in source['roads']:
    if road['from']=='morrow-bay' and road['to'] in ['ironhaven','redwood-heights']:continue
    path=np.array(road['points'])
    for i in range(9,len(path)-12,2):
        xx,_,zz=path[i]
        dx,_,dz=path[i+1]-path[i]
        for direction in [-1,1]:
            if math.sin(i*.064+direction*2.1)+.4*math.sin(i*.19)<-.21:continue
            k=direction*uni(9.7,13.6)/math.hypot(dx,dz)
            px,pz=xx-dz*k,zz+dx*k
            for n in range(6):
                size=uni(2.2,4.2)
                place(1,px+uni(-1.5,1.5),pz+uni(-1.5,1.5),size*1.6,size,.05,uni(0,6.28))
            place(11,px,pz,uni(5.8,9.4),uni(4.5,7.9),.18,uni(0,6.28))
# Restoration planting on the port's raised berms and around the quay.
for road in source['roads']:
    if road['from']!='morrow-bay' or road['to']!='ironhaven':continue
    for k,(xx,y,zz) in enumerate(road['points']):
        if not 2810<xx<3370:continue
        for side in [-1,1]:
            bank=zz+side*uni(10.6,16.5)
            for _ in range(5):
                size=uni(2.2,4.1)
                place(0,xx+uni(-2,2),bank+uni(-1,1),size,size,.06,uni(0,6.28))
            if uni()<.31:
                size=uni(1.4,4.6)
                place(5,xx,bank,size,size,.2*size,uni(0,6.28))
            for _ in range(int(uni(1,6))):
                place(11,xx+uni(-2,2),bank+uni(-1.7,1.7),uni(4,11),uni(3.6,8),.12,uni(0,6.28))
            if k%5==0 and xx<3320:
                place(9,xx,bank+side*1.2,uni(1.5,2.35),uni(1.5,2.25),.24,uni(0,6.28))
            if k%4==0 and xx<3240:place(7,xx,bank+side*6,6,uni(7,11),.45,uni(0,6.28))
# Green buffers at terminals, planted back from sight triangles and signs.
for key,(cx,cz) in sites.items():
    if key=='morrow-bay':continue
    # Low shrub islands beside the arrival kerbs, set back from sight lines.
    if key not in ('ironhaven','delta-junction'):
        for side in [-1,1]:
            for j in range(22):
                xx=cx+side*uni(10,20)
                zz=cz+(-1 if j%2 else 1)*uni(30,62)
                place(11,xx,zz,uni(5,11),uni(4,8),.15,uni(0,6.28))
                if j%3==0:place(5,xx,zz,uni(2,4),3,.67,uni(0,6.28))
    for corner in range(4):
        for i in range(26):
            xx=cx+(-1 if corner&1 else 1)*uni(14,66)
            zz=cz+(-1 if corner&2 else 1)*uni(13,59)
            if abs(xx-cx)<30 and abs(zz-cz)<30:continue
            if key=='ironhaven' and abs(zz-cz)>20:continue
            if key=='delta-junction' and (xx-cx)*(zz-cz)>0:continue
            if key=='saltmere' and xx<cx:continue
            if i%4==0:
                if key=='silica-valley':place(10,xx,zz,1.4,1.5,.18,uni(0,6.28))
                elif key=='redwood-heights':place(7,xx,zz,uni(7,10),uni(9,16),.34,uni(0,6.28))
                else:place(9,xx,zz,2.1,2.5,.18,uni(0,6.28))
            else:
                size=uni(2.1,6.5)
                place(11,xx,zz,size*2.2,size*1.5,.11,uni(0,6.28))

# Keep established settlement buffers, but replace the oversized stand-ins
# at their surveyed anchor. No new tall growth within the protected verge.
stand_source=groups
groups=defaultdict(list)
rng=np.random.default_rng(91262)
uni=rng.uniform
for key,rows in stand_source.items():
    kind=key[0]
    for row in rows:
        xx,zz=row[3],row[11]
        i,j=round((xx-X0)/STEP),round((zz-Z0)/STEP)
        wet,wood,beach,flow=ecology[j,i]/255.
        if kind in (7,9) and dist[j,i]>18 and yard[j,i]<.2:
            if wet>.44 or tideline[j,i]<8:
                continue
            if wood>.29 or (zz<-1940 and xx<1800):
                if uni()<.16:continue
                tree=12 if zz<-1900 and xx<1800 and uni()<.61 else 13
                scale=uni(.67,1.18)*(.8+.28*wood)
                place(tree,xx,zz,scale,scale,.49,uni(0,math.tau))
                if dist[j,i]<64 and wood>.54 and uni()<.46:
                    size=uni(.58,1.42)
                    place(18,xx+1.4,zz+1.5,size,size,.053,uni(0,math.tau))
                continue
        if kind==7:
            # The original young fir scan is now always understory.
            size=uni(1.04,2.16)
            place(7,xx,zz,size,size,.13,uni(0,math.tau))
            continue
        if kind==9 and (zz>4400 or xx>5400) and uni()<.62:
            # Open the southern grassland. Keep the trees in drainage folds.
            if flow<.27:continue
            size=uni(.59,.97)
            place(19,xx,zz,size,size,.28,uni(0,math.tau))
            continue
        if kind==6 and (wet>.25 or tideline[j,i]<4):continue
        if kind in (0,1,2,3,4,11) and (wet>.5 or beach>.64):continue
        groups[key].append(row)

# Wet banks, young reed islands, flotsam at the drift line, fallen trees
# and buttresses. Only use actual local grades, with separate seed stream.
candidates=(dist>18)&(dist<245)&(h>-1.31)&(yard<.15)&(np.maximum(abs(x),abs(z))>265)
for cx,cz in sites.values():
    candidates&=np.maximum(abs(x-cx),abs(z-cz))>64
for j,i in zip(*np.nonzero(candidates)):
    xx,zz=X[i],Z[j]
    mud,wood,beach,flow=ecology[j,i]/255.
    coast=tideline[j,i]
    incline=slope[j,i]
    if mud>.24 and abs(coast)<51 and h[j,i]<.56 and uni()<.75:
        for k in range(7):
            size=uni(.38,.96)
            place(14,xx+uni(-2.8,2.8),zz+uni(-2.8,2.8),size,size,.13,uni(0,math.tau))
    if (wood>.56 and incline<.19 and dist[j,i]<79 and uni()<.038) or (
            beach>.23 and 2.<coast<14 and incline<.15 and uni()<.073):
        size=uni(.49,1.04)
        angle=math.atan2(gx[j,i],gz[j,i])
        # The root plate and broken tip must both intersect the bed.
        dx,dz=math.cos(angle)*2.6*size,-math.sin(angle)*2.6*size
        sink=max(.165,float(h[j,i])-min(sample(xx+dx,zz+dz),sample(xx-dx,zz-dz))+.1)
        if sink<.4*size:place(15,xx,zz,size,size,sink,angle)
    if coast>1 and dist[j,i]>23 and (incline>.54 or (coast<19 and incline>.29)):
        if uni()<(.22 if coast<19 else .033):
            size=uni(.44,1.04)
            angle=math.atan2(gx[j,i],gz[j,i])
            # Embed along strike, undercut front parallel to the bed contour.
            drop=0.
            for k in (-5.,-1.,4.):
                drop=max(drop,h[j,i]-sample(xx+k*size*math.cos(angle),zz-k*size*math.sin(angle)))
            if drop<1.51*size and coast>size*3.:
                place(16,xx,zz,size*uni(.93,1.18),size*uni(.69,1.24),1.18*size+.3*drop,angle+uni(-.23,.23))
    if incline>.29 and talus[j,i]>.14 and uni()<.16:
        size=uni(.88,2.62)
        place(5,xx,zz,size,size,size*.22,uni(0,math.tau))

# Low edge growth arrives in drifts behind the galvanized rail. The
# canopy setback is deliberately wider than the ground-cover setback.
for road in source["roads"]:
    pts=np.asarray(road["points"])
    for i in range(14,len(pts)-14,2):
        xx,_,zz=pts[i]
        if sample(xx,zz)<-1.:continue
        xdir,_,zdir=pts[i+1]-pts[i-1]
        length=math.hypot(xdir,zdir)
        for side in (-1,1):
            r=uni(11.3,16.1)
            px,pz=xx-side*zdir*r/length,zz+side*xdir*r/length
            u,v=round((px-X0)/STEP),round((pz-Z0)/STEP)
            if yard[v,u]>.35 or fold[v,u]+.51*micro[v,u]<-.12:continue
            if any(max(abs(px-a),abs(pz-b))<63 for a,b in sites.values()):continue
            if wetland[v,u]>.33:
                for _ in range(5):
                    size=uni(.35,.86)
                    place(14,px+uni(-2.,2.),pz+uni(-2.,2.),size,size,.08,uni(0,math.tau))
            elif (pz<-1450 or ecology[v,u,1]>100) and uni()<.62:
                for _ in range(2):
                    size=uni(.68,1.32)
                    place(18,px+uni(-2.,2.),pz+uni(-2.,2.),size,size,.08,uni(0,math.tau))
            else:
                for _ in range(4):
                    size=uni(.15,.33)
                    place(14,px+uni(-2.,2.),pz+uni(-2.,2.),size*1.64,size,.044,uni(0,math.tau))
# Flared drain outlets point away from the dry embankment and sit below
# its shoulder. The existing deck owns all traversable collision.
for road in source["roads"]:
    pts=np.array(road["points"])
    last=-100
    for i in range(21,len(pts)-21):
        xx,yy,zz=pts[i]
        if i-last<32 or sample(xx,zz)<-1.15:continue
        dx,_,dz=pts[i+1]-pts[i-1]
        for side in (-1,1):
            yaw=math.atan2(-dz*side,dx*side)
            px,pz=xx+10.15*math.sin(yaw),zz+10.15*math.cos(yaw)
            u,v=round((px-X0)/STEP),round((pz-Z0)/STEP)
            if ecology[v,u,3]<28 or slope[v,u]>.28 or sample(px,pz)>yy-.3:continue
            place(17,px,pz,1.,1.,.22,yaw)
            last=i
            break

# Half-float elevations in metres. No cross-bank smoothing. The water
# shader uses the terrain triangle diagonal and the same survey extent.
payload=bytearray(struct.pack('<IIII',len(tiles),len(groups),len(X),len(Z)))
payload.extend(h.astype('<f2').tobytes())
payload.extend(ecology.tobytes())
payload.extend(b''.join(tiles))
counts=Counter()
for (kind,_,_),rows in sorted(groups.items()):
    counts[kind]+=len(rows)
    payload.extend(struct.pack('<II',kind,len(rows)))
    payload.extend(np.array(rows,dtype='<f4').tobytes())
OUT.write_bytes(b'MBR3'+source['revision'].encode()+struct.pack('<I',len(payload))+zlib.compress(payload,6))
print('relief',len(tiles),'tiles',len(groups),'stands',counts,'bytes',OUT.stat().st_size)
