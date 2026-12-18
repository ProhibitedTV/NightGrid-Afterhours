"""Original Cascadia coachwork. Axes in Godot metres, nose -Z, road y=0.
Run from project root with Python 3.11. Shared hardpoints drive game physics too.
"""
from dataclasses import dataclass
from hashlib import sha256
from pathlib import Path
from math import sin, cos, pi, sqrt
import json
from author_cinder_r9 import (Mesh, PAINT, FORGED, HEAD_SEAL, DARK, GLASS, SEAT, ALLOY, HEAD, TAIL, REVERSE,
                             TITANIUM, SEAM, GRILLE, REFLECTOR, MATERIALS,
                             ease, interpolate, quad, skin, surfaces_from, tube, write_model)

OUT = Path(__file__).resolve().parents[2] / 'assets/models/nightgrid/motor_pool'


@dataclass
class Profile:
    key: str
    half: float
    width: float
    radius: float
    axles: tuple
    # lower windscreen / upper windscreen / roof end / backlight foot
    greenhouse: tuple
    belt: float
    height: float
    door: tuple
    sill: float
    nose: float
    hip: float
    taper: float


PROFILES = [
    Profile("kite_rs", 1.93, .894, .308, (-1.24, 1.235), (-1.11,-.32,1.287,1.795),
            .888,1.445,(-.795,.648),.155,.672,.981,.18),
    Profile("regent_lx", 2.54, .977, .354, (-1.55,1.46), (-1.36,-.315,.91,2.012),
            .939,1.477,(-1.035,.218),.154,.743,1.034,.208),
    Profile("tor_t4", 2.691,1.059,.408,(-1.682,1.568),(-1.41,-.746,.559,.70),
            1.202,1.873,(-1.09,.38),.287,1.021,1.23,.155),
    Profile("relay_c8", 2.756,1.027,.361,(-1.756,1.661),(-2.28,-1.61,2.58,2.707),
            1.148,2.358,(-1.28,-.042),.238,.916,1.15,.092)
]


def channels():
    return [Mesh() for _ in MATERIALS]


def span(a,b,n):
    return [a+(b-a)*i/n for i in range(n+1)]


def pairs(values):
    return zip(values,values[1:])


def trim(m, pts, r):
    for a,b in pairs(pts):
        tube(m,a,b,r,7)


def contour(m, cx, cy, z, w, h, r, facing, lift=0):
    """Tessellate the stamped perimeter across the car so it bends with the nose."""
    r = min(w*.49, h*.49, r)
    half = w*.5
    cuts = [half - r + r*sin(a) for a in span(0,pi/2,4)]
    middle = span(-half+r,half-r,max(1,round(w/.046)))
    def edge(x):
        y = h*.5 - r + sqrt(max(0,r*r-max(0,abs(x)-half+r)**2))
        return [(cx+x,cy+lift*x+dy,z) for dy in (-y,y)]
    samples = [-q for q in reversed(cuts[1:])] + middle + cuts[1:]
    for l,k in pairs(samples):
        skin(m,edge(l),edge(k),(0,0,facing))


def wrap_end(x,y,z,p):
    """Share a compound sweep between lamp, aperture, skin and hood edges.

    Return displacement and its gradient so the same inverse-transpose also
    bends the polished normals. Hold the wheel cut and all hinge stations.
    """
    sign = -1 if z<0 else 1
    edge = p.half
    radius = edge - abs(p.axles[0 if z<0 else 1]) - p.radius - .064
    t = min(1.,max(0.,(abs(z)-edge)/radius+1.))
    a = t*t*(3-2*t)
    sweep = {"kite_rs":.135,"regent_lx":.237,"relay_c8":.101,"tor_t4":.128}[p.key]
    if z>0:
        sweep *= .62
    u=x/p.width
    k=(y-(p.nose if z<0 else p.hip)+.19)
    # Round the leading edge back above and below the impact beam.
    dz = sweep*(.47*u*u+.53*u**4) + .137*k*k
    return (-sign*dz*a,-sign*a*sweep*(.94*u+2.12*u**3)/p.width,
            -sign*a*.274*k,-6*t*(1-t)*dz/radius)


def sheet(batch,p):
    from author_cinder_r9 import normalize
    for mesh in batch:
        for i,(x,y,z) in enumerate(mesh.positions):
            if abs(z) < p.half-.72:
                continue
            dz,dx,dy,ds=wrap_end(x,y,z,p)
            nx,ny,nz=mesh.normals[i]
            # z' = z + dz(x,y,z). Preserve edge breaks in imported normals.
            d=1.+ds
            if d <= .01:
                raise ValueError((p.key,"folded panel",x,y,z))
            mesh.normals[i]=normalize((nx*d-dx*nz,ny*d-dy*nz,nz))
            mesh.positions[i]=(x,y,z+dz)
    return surfaces_from(batch)


def folded_arch(batch,profile,axle,s,flank,tall):
    # Return the outer lip into the dark liner. The outer edge follows the
    # wheel radius rather than the shoulder height (most obvious over the tire).
    reach=profile.radius+.065
    def rib(angle):
        z=axle+reach*cos(angle)
        x,y,_=flank(z,s)[1]
        h=sin(angle)**.82
        return [(x+s*dx,y+dy*h,z+dy*cos(angle)) for dx,dy in
                ((-.028,-.009),(.016,.0),(.033,.014),(.037,.043),(.021,.068),(-.01,.077))]
    for a,b in pairs(span(0,pi,40)):
        l,r=rib(a),rib(b)
        skin(batch[DARK],l[:3],r[:3],(s,-.36,0))
        skin(batch[GRILLE if tall else PAINT],l[2:],r[2:],(s,.2,0))


def radiator(batch,p,y,h):
    """Cast intake border, recessed grille and louvres share the nose sweep."""
    w=p.width
    saloon=p.key=="regent_lx"
    hatch=p.key=="kite_rs"
    van=p.key=="relay_c8"
    truck=p.key=="tor_t4"
    width=w*(.685 if saloon else (.572 if hatch else .675))
    # Matched sections eliminate seams between the trim and sloping throat.
    def ring(layer):
        extra,depth=layer
        ex=width+extra
        ey=h*.5+extra
        nodes=[]
        for i,(sx,sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
            r=min(.046,ey*.48)
            for a in span(i*pi*.5,(i+1)*pi*.5,6):
                x=(ex-r)*sx+cos(a)*r
                v=(ey-r)*sy+sin(a)*r
                nodes.append((x,v))
        result=[]
        for a,b in pairs(nodes+[nodes[0]]):
            n=28 if abs(b[0]-a[0])>.4 else 1
            for k in range(n):
                x=a[0]+(b[0]-a[0])*k/n
                v=a[1]+(b[1]-a[1])*k/n
                tilt=(.45 if hatch else (-.39 if saloon else 0.))*(v/width)
                result.append((x*(1+tilt),v+y,-p.half-depth))
        return result
    # Keep the segmentation identical through each return.
    layers=[(.036,-.002),(.022,.054),(.012,.063),(.004,.060),(-.014,.011)]
    for j,(a,b) in enumerate(pairs(layers)):
        l,r=ring(a),ring(b)
        assert len(l)==len(r)
        mat=(PAINT if not truck else FORGED,ALLOY if saloon else FORGED,
             TITANIUM if not hatch else GRILLE,DARK)[j]
        for i in range(len(l)):
            quad(batch[mat],l[i-1],l[i],r[i],r[i-1],(0,0,-1))
    contour(batch[HEAD_SEAL],0,y,-p.half-.009,width*2+.017,h+.012,.038,-1)
    if hatch:
        pitch=.037
        for j in range(-1,2):
            for i in range(-12,13):
                x=(i+.5*(j%2))*pitch
                cy=y+j*.032
                for a,b in pairs(span(pi/6,pi/6+2*pi,6)):
                    def cell(t):
                        return [(x+cos(t)*r,cy+sin(t)*r,-p.half-d)
                                for r,d in ((.021,.029),(.018,.029),(.017,.01))]
                    skin(batch[FORGED],cell(a),cell(b),(-cos((a+b)/2),-sin((a+b)/2),-.55))
    elif saloon:
        for x in span(-width+.076,width-.076,21):
            def bar(t):
                u=x*(1-.39*t/width)
                return [(u+dx,y+t,-p.half-d) for dx,d in
                        ((-.011,.011),(-.005,.033),(.004,.037),(.011,.012))]
            lower,upper=bar(-h*.424),bar(h*.424)
            for j,channel in enumerate((GRILLE,TITANIUM,GRILLE)):
                skin(batch[channel],lower[j:j+2],upper[j:j+2],(0,0,-1))
    else:
        for dy in span(-h*.36,h*.36,4 if van else 7):
            for a,b in pairs(span(-width+.04,width-.04,28)):
                def fin(x):
                    return [(x,y+dy+t,-p.half-d) for t,d in
                            ((-.014,.011),(.004,.036),(.009,.036),(.015,.011))]
                skin(batch[FORGED if truck else TITANIUM],fin(a),fin(b),(0,.31,-1))
        if truck:
            for x in span(-.54,.54,7):
                contour(batch[DARK],x,y,-p.half-.039,.035,h*.91,.009,-1)




def author(p):
    m, left, right = channels(),channels(),channels()
    parts = {}
    a,b,c,d = p.greenhouse
    f,r = p.axles
    start,end = p.door
    van,truck,limo = p.key=="relay_c8", p.key=="tor_t4", p.key=="regent_lx"
    tall = van or truck
    half,w = p.half,p.width
    reach = p.radius+.065
    sockets = {}
    for side,label in ((-1,"L"),(1,"R")):
        for z,which in ((f,"F"),(r,"R")):
            sockets["Wheel"+which+label]=(side*(w-.152),p.radius,z)
    seat_z = end - (.365 if limo else .45)
    sockets.update(SeatDriver=(-w*.476,p.belt-.43,seat_z), SeatPassenger=(w*.476,p.belt-.43,seat_z),
                   CameraDriver=(-w*.476,p.height-.226,seat_z-.055),AudioMotor=(0,.5,f))
    stations = [(-half,w*(.921 if tall else .884),p.nose),
                (-half+.262,w*.986,p.nose+(.049 if tall else .075)),
                (f,w,p.belt-.037),(-.38,w*.929,p.belt),
                (.5,w*.947,p.belt+.036),(r,w,p.hip),
                (half-.189,w*.985,p.hip-.009),(half,w*(.916 if tall else .859),p.hip-.073)]

    def lower(z):
        dx = min(abs(z-f),abs(z-r))
        return p.sill + (p.radius+reach-p.sill)*sqrt(max(0,1-(dx/reach)**2))**.71

    def flank(z,s):
        width,y = interpolate(stations,z)
        low = lower(z)
        flare = (.057 if truck else .024)*ease(.68,reach-.045,min(abs(z-f),abs(z-r)))
        return [(s*(width-offset+flare*(1-t)),low+(y-low)*t,z) for t,offset in
                ((0,.063),(.058,.027),(.114,.016),(.21,.026),(.43,.056),(.64,.027),
                 (.776,.002),(.813,.004),(.845,.013),(.924,.023),(.974,.042),(1,.071))]

    def top(z,u):
        width,y = interpolate(stations,z)
        lobe = ease(-half,a,z)*(1-ease(a-.22,a,z))
        crown = .057*(1-u**4) + .042*lobe*(1-ease(.31,.45,abs(u)))
        brow = .036*sin(pi*ease(.56,1,abs(u)))**2 * ease(-half+.025,f,z)
        return ((width-.071)*u,y+crown+brow,z)

    def roof(z,u):
        # Crown and rear taper are shared by the rail and the glass seal.
        v = (z-b)/(c-b)
        edge = p.height-.066-(.031 if tall else .079)*(2*v-1)**2
        return (u*(w-p.taper-.024*(2*v-1)**2),edge+.066*(1-u**4),z)

    def rail(z,s,frac):
        high = min(c,max(b,z))
        if z<b:
            frac = min(frac,(z-a)/(b-a))
        if z>c:
            frac = min(frac,(d-z)/(d-c))
        lo,hi=top(z,s),roof(high,s)
        return (lo[0]*(1-frac)+hi[0]*frac+s*.012*sin(pi*frac),
                lo[1]*(1-frac)+hi[1]*frac,z)

    # Use exact cut stations. Door and fixed skin share boundaries.
    cuts=set(span(-half,half,78)+[a,b,c,d,start,end,half-.189,a+.073,d-.14,end-.045,end+.068])
    for axle in p.axles:
        cuts.update(axle+reach*cos(i*pi/34) for i in range(35))
    grid=sorted(cuts)
    us=span(-1,1,32)
    for z,t in pairs(grid):
        mid=(z+t)*.5
        for side,door in ((-1,left),(1,right)):
            band=door if start<mid<end else m
            row,nxt=flank(z,side),flank(t,side)
            skin(band[PAINT],row[2:],nxt[2:],(side,0,0))
            skin(m[DARK],row[:3],nxt[:3],(side,0,0))
            zz=[(side*(w-.405),lower(k),k) for k in (z,t)]
            quad(m[GRILLE],row[0],nxt[0],zz[1],zz[0],(0,-1,0))
            quad(m[DARK],*zz,(zz[1][0],p.sill-.013,t),(zz[0][0],p.sill-.013,z),(side,0,0))
            if f+reach<mid<r-reach:
                tube(m[TITANIUM if limo else DARK],row[2],nxt[2],.012,6)

            if a<mid<d:
                # Clipped upper edge of the side glass follows A/C posts.
                material=PAINT if (van and mid>end) or mid<a+.073 or mid>d-.14 else GLASS
                if end-.045<mid<end+.068:
                    material=SEAM
                ymax=lambda k: min(1.,(k-a)/(b-a),(d-k)/(d-c))
                def row_at(k):
                    return [rail(k,side,ymax(k)*v) for v in (0,.49,1)]
                skin(band[material],row_at(z),row_at(t),(side,0,0))
                def surround(k):
                    bot,_,cap = row_at(k)
                    def at(pt,dx,dy):
                        return pt[0]+dx*side,pt[1]+dy,k
                    return [at(bot,-.012,-.008),at(bot,.023,.001),at(bot,.017,.036),
                            at(cap,.019,-.036),at(cap,.029,-.019),at(cap,.021,.008),at(cap,-.022,.008)]
                g,h=surround(z),surround(t)
                skin(band[TITANIUM if limo else DARK],g[:3],h[:3],(side,0,0))
                skin(band[DARK],g[3:5],h[3:5],(side,0,0))
                skin(band[GRILLE if not limo else ALLOY],g[4:],h[4:],(side,1,0))
        if mid<a or mid>d:
            if truck and mid>d and mid<half-.189:
                for u in (-1,1):
                    out1,out2=top(z,u),top(t,u)
                    lip=lambda k:(u*(w-.196),p.hip+.024,k)
                    skin(m[PAINT],[out1,lip(z)],[out2,lip(t)],(0,1,0))
                    skin(m[GRILLE],[lip(z),(lip(z)[0],.703,z)],[lip(t),(lip(t)[0],.703,t)],(-u,0,0))
            else:
                skin(m[PAINT],[top(z,u) for u in us],[top(t,u) for u in us],(0,1,0))
        if b<mid<c:
            skin(m[PAINT],[roof(z,u) for u in us],[roof(t,u) for u in us],(0,1,0))
    if truck:
        wall=w-.196
        quad(m[GRILLE],(-wall,.703,d),(wall,.703,d),(wall,.703,half),(-wall,.703,half),(0,1,0))
        for z,sign in ((d,1),(min(k for k in grid if k>=half-.189),-1)):
            quad(m[DARK],(-wall,.70,z),(wall,.70,z),(wall,p.hip+.024,z),(-wall,p.hip+.024,z),(0,0,sign))
        for x in span(-wall+.05,wall-.05,24):
            tube(m[DARK],(x,.703,d),(x,.703,half-.12),.022,8)
    # Sliding window reveal and lower door panel on the courier van.
    if van:
        for side,door in ((-1,left),(1,right)):
            k=start+.016
            trim(door[DARK],[rail(k,side,v) for v in span(0,1,6)],.029)
    # Laminated screens with opaque blackout borders and a bowed centre.
    for low,high,face in ((a,b,-1),(d,c,1)):
        def screen(v,u):
            a0,a1=top(low,u),roof(high,u)
            k=low+(high-low)*v
            return (a0[0]*(1-v)+a1[0]*v+u*.012*sin(pi*v),
                    a0[1]*(1-v)+a1[1]*v+.016*sin(pi*v)*(1-u*u),
                    k+face*.035*sin(pi*v)*(1-u*u))
        for v,t in pairs([0,.055,.21,.47,.74,.934,1]):
            mat=PAINT if van and face>0 else SEAM if v==0 or t==1 else GLASS
            skin(m[mat],[screen(v,u) for u in us],[screen(t,u) for u in us],(0,.45,face))
        for s in (-1,1):
            trim(m[PAINT],[screen(v,s) for v in span(0,1,8)],.036)
    for s,side,door in ((-1,"L",left),(1,"R",right)):
        sockets["DoorHinge"+side]=flank(start,s)[6]
        for z in (start,end):
            pts=flank(z,s)[2:]
            trim(m[SEAM],pts,.0045)
            trim(door[SEAM],[pts[-1],rail(z,s,1)],.012)
            skin(door[DARK],pts,[(x-.076*s,y,k) for x,y,k in pts],(0,0,1 if z==end else -1))
        # Form the belt pad and door lining against the shoulder. Continue
        # the inner return forward under the fixed quarter glass on the van.
        for z,t in pairs(span(a,end,24)):
            for lo,hi in pairs(sorted(set([z,t]+([start] if z<start<t else [])))):
                inside=door if lo>=start else m
                def lining(k):
                    x,y,_=flank(k,s)[-1]
                    return [(x-s*dx,y+dy,k) for dx,dy in ((0,0),(.013,.008),(.06,.005),(.084,-.013),
                        (.09,-.043),(.088,-.068),(.083,-.078),(.062,-.086),(.042,-.116),(.019,-.28))]
                u,v=lining(lo),lining(hi)
                skin(inside[GRILLE],u[:3],v[:3],(0,1,0))
                skin(inside[SEAT],u[2:6],v[2:6],(-s,.36,0))
                skin(inside[TITANIUM if limo else DARK],u[5:8],v[5:8],(-s,0,0))
                skin(inside[GRILLE],u[7:],v[7:],(-s,0,0))
        skin(door[SEAT],[(x-s*.076,y,k) for x,y,k in flank(start,s)[2:-3]],
             [(x-s*.076,y,k) for x,y,k in flank(end,s)[2:-3]],(-s,0,0))
        def handle(group,z):
            x,y,_=flank(z,s)[6]
            trim(group[TITANIUM],[(x,y,z-.13),(x+.029*s,y,z-.107),(x+.03*s,y,z+.048),(x,y,z+.065)],.013)
        handle(door,end-.145)
        if limo or van:
            handle(m,.87 if limo else .26)
            trim(m[SEAM],flank(1.032,s)[2:],.005)
        if van:
            for y in (1.37,2.066):
                trim(m[TITANIUM],[rail(z,s,(y-p.belt)/(p.height-p.belt)) for z in span(.137,2.41,12)],.016)
            trim(m[SEAM],[rail(1.032,s,v) for v in span(0,1,6)],.009)
        if tall:
            trim(m[TITANIUM],[(s*(w-.25),roof(k,.76)[1],k) for k in span(b,c,22)],.024)
        # Support the moving mirror cup on the actual door skin. The tall
        # van carries a forward arm to clear the standing-height sill.
        loc=top(start+.112,s)
        y={"kite_rs":1.026,"regent_lx":1.077,"tor_t4":1.343,"relay_c8":1.571}[p.key]
        target=(s*(w+.083),y,start+.131 if not van else -1.333)
        joint=(s*(w+.041),loc[1]+.089,loc[2])
        tube(door[GRILLE],loc,joint,.032,12)
        tube(door[GRILLE],joint,target,.019,12)
        if van:
            tube(door[GRILLE],(s*.973,1.141,-1.246),target,.014,10)

    # Undertray, scuttle, trimmed seats, bolsters and head restraints.
    for y,normal,z1,z2 in ((p.sill,-1,-half,half),(p.sill+.105,1,a,d),(p.belt-.047,1,a,start+.23)):
        q=w-.133
        quad(m[DARK],(-q,y,z1),(q,y,z1),(q,y,z2),(-q,y,z2),(0,normal,0))
    for name in ("SeatDriver","SeatPassenger"):
        x,y,z=sockets[name]
        for dy,offset,radius in ((.097,.195,.112),(.286,.238,.111),(.489,.274,.085)):
            tube(m[SEAT],(x-.153,y+dy,z+offset),(x+.153,y+dy,z+offset),radius,16)
        for u in (-1,1):
            tube(m[SEAT],(x+u*.178,y,z+.143),(x+u*.169,y+.41,z+.251),.065,14)
    for sign in (-1,1):
        z=sign*half
        front=sign<0
        edge=flank(z,1)
        # Carry every crease around from the wing into the fascias.
        for i,(v,t) in enumerate(pairs(edge)):
            mat=GRILLE if i<2 else PAINT
            for l,h in pairs(us):
                skin(m[mat],[(pt[0]*l,pt[1],z) for pt in (v,t)],
                     [(pt[0]*h,pt[1],z) for pt in (v,t)],(0,0,sign))
        for l,h in pairs(us):
            quad(m[PAINT],top(z,l),top(z,h),(top(z,h)[0],edge[-1][1],z),(top(z,l)[0],edge[-1][1],z),(0,0,sign))
        def bezel(mat,x,y,depth,width,height,rad=.015,tilt=0):
            contour(m[mat],x,y,z+depth*sign,width,height,rad,sign,tilt)
        light_y=edge[-1][1]-.107
        if front:
            bezel(HEAD_SEAL,0,light_y,.003,1.35*w,.113,.051)
            gh=light_y-p.sill-.263
            gy=p.sill+.151+gh*.5
            radiator(m,p,gy,gh)
            bezel(ALLOY,0,light_y,.009,.113,.034,.012)
        else:
            bezel(SEAM,0,light_y,.004,1.43*w,.118,.045)
            bezel(DARK,0,light_y-.221,.004,.515,.162,.02)
            bezel(TITANIUM,0,light_y-.221,.006,.458,.112,.008)
            if truck:
                for x in (-.775,.775):
                    trim(m[SEAM],[(x,p.sill+.178,z+.013),(x,p.hip-.09,z+.014)],.008)
            if van:
                trim(m[SEAM],[(0,p.sill+.11,z+.015),(0,1.062,z+.015)],.009)
            if truck:
                bezel(GRILLE,0,light_y,.016,.325,.075)
        bezel(TITANIUM,0,p.sill+.052,.004,w*1.53,.019,.009)
        for side,s in (("L",-1),("R",1)):
            key=("HeadLamp" if front else "TailLamp")+side
            x=w*.562*s
            y=light_y
            sockets[("Headlamp" if front else "Taillamp")+side]=(x,y,z+sign*.046)
            light=HEAD if front else TAIL
            if van:
                bezel(GRILLE,x,y-.071,.013,.252,.305,.042)
                for dy in (.009,-.082):
                    bezel(TITANIUM,x,y+dy,.016,.194,.074,.019)
                    bezel(light,x,y+dy,.018,.162,.042,.012)
                bezel(REFLECTOR,x,y-.168,.016,.196,.036,.012)
                bezel(REVERSE,x,y+.056,.018,.175,.013,.005)
            elif limo:
                bezel(GRILLE,x,y,.017,.47,.122,.043,s*.131)
                for k in range(4):
                    ox=(k-1.5)*.073
                    bezel(light,x+s*ox,y+ox*.131,.023,.047,.041,.014,s*.131)
                for dy in [-.041,.041]:
                    bezel(REVERSE if dy<0 else light,x,y+dy,.022,.39,.012,.005,s*.131)
                bezel(REFLECTOR,x+s*.175,y+.022,.025,.031,.046,.012)
                if not front:
                    bezel(TAIL,s*.226,y+.01,.012,.456,.022,.009)
            elif truck:
                bezel(GRILLE,x,y-.01,.013,.38,.203,.04)
                bezel(ALLOY,x,y-.01,.016,.179,.179,.087)
                bezel(SEAM,x,y-.01,.019,.16,.16,.079)
                bezel(light,x,y-.01,.021,.122,.122,.060)
                bezel(REVERSE,x-s*.129,y-.01,.016,.024,.129,.011)
                bezel(REFLECTOR,x+s*.129,y-.01,.016,.024,.129,.011)
                if front:
                    trim(m[TITANIUM],[(s*.54,.33,z),(s*.54,.417,z-.139),(s*.56,.737,z-.132),(s*.66,.788,z)],.029)
                    tube(m[GRILLE],(0,.609,z-.126),(s*.56,.609,z-.126),.033,12)
            else:
                tilt=s*(.04 if tall else .117)
                bezel(SEAM,x,y,.011,.403,.176,.042,tilt)
                bezel(TITANIUM,x,y,.013,.373,.145,.032,tilt)
                bezel(GRILLE,x,y,.015,.356,.13,.025,tilt)
                for i in (-1,1):
                    lx=x+s*i*.064
                    ly=y+tilt*(lx-x)
                    bezel(ALLOY,lx,ly,.017,.098,.071,.034,tilt)
                    bezel(HEAD if front else TAIL,lx,ly,.021,.079,.052,.025,tilt)
                bezel(HEAD if front else TAIL,x,y+.049,.019,.298,.015,.007,tilt)
                if front:
                    bezel(REVERSE,x,y-.048,.019,.308,.012,.005,tilt)
                    bezel(GRILLE,s*w*.71,p.sill+.263,.012,.113,.181,.035)
                else:
                    bezel(REVERSE,x,y-.047,.019,.145,.014,.005,tilt)
                    bezel(TAIL,s*.238,y,.009,.427,.018,.008)
                bezel(REFLECTOR,x+.145*s,y+tilt*.145*s,.023,.026,.076,.012,tilt)
            if not front and not van:
                bezel(GRILLE,x,p.sill+.21,.009,.21,.101,.047)
                bezel(TITANIUM,x,p.sill+.21,.012,.157,.063,.031)
                bezel(SEAM,x,p.sill+.21,.014,.133,.047,.023)
            for tag,ch in (("Guide",HEAD if front else TAIL),("DRL" if front else "Reverse",REVERSE),("Indicator",REFLECTOR)):
                isolated=channels()
                isolated[ch],m[ch]=m[ch],isolated[ch]
                parts[key+"_"+tag]=sheet(isolated,p)
    if limo or p.key=="kite_rs":
        for x in (-.416,.416):
            tube(m[SEAT],(x-.181,p.belt-.018,1.004),(x+.181,p.belt-.018,1.004),.124,12)
        quad(m[DARK],(-.75,p.belt-.026,1.06),(.75,p.belt-.026,1.06),
             (.75,p.belt-.026,d),(-.75,p.belt-.026,d),(0,1,0))
    if van:
        for x in (-.932,.932):
            trim(m[PAINT],[(x,p.belt+.10,z) for z in span(.11,half-.2,12)],.029)
        quad(m[DARK],(-.91,p.sill,0),(.91,p.sill,0),(.91,p.height-.10,0),(-.91,p.height-.10,0),(0,0,-1))
    if truck or van:
        for s in (-1,1):
            trim(m[TITANIUM],[(s*(w-.121),p.sill+.04,start),(s*w,p.sill,start+.136),
                               (s*w,p.sill,end-.041),(s*(w-.122),p.sill+.04,end+.076)],.051)
    if truck:
        for s in (-1,1):
            for xx in (-.1,.1):
                xx=s*(w-.112)+xx*.23
                trim(m[DARK],[(xx,p.hip+.035,d),(xx,p.hip+.035,half-.191)],.026)
        trim(m[TITANIUM],[(-.894,p.hip-.011,.975),(-.793,1.738,.852),
                           (.793,1.738,.852),(.894,p.hip-.011,.975)],.047)
        for s in (-1,1):
            tube(m[TITANIUM],(s*.82,1.62,.87),(s*.95,p.hip+.03,1.61),.043,14)
    if not tall:
        # Form a short swept lip following the rear edge.
        deck=c if not limo else half-.134
        edge=(lambda u: roof(deck,u)) if not limo else (lambda u: top(deck,u))
        def blade(u):
            x,y,z=edge(u)
            return [(x,y+.003,z),(x,y+.042,z+.046),(x,y+.051,z+.135),
                    (x,y+.026,z+.132),(x,y-.012,z+.025)]
        for u,v in pairs(span(-.952,.952,22)):
            skin(m[DARK],blade(u)[:3],blade(v)[:3],(0,1,0))
            skin(m[GRILLE],blade(u)[2:],blade(v)[2:],(0,-.6,1))
    # A deep return on each end: segmented bumper surface wraps into the flanks.
    for sign in (-1,1):
        z=sign*half
        height=p.sill+.091
        x0=flank(z,1)[2][0]
        def valance(u):
            depth=.041+.055*(1-u*u)
            y=height+.031*abs(u)**4
            return [(x0*u,y+dy,z+sign*depth*k) for dy,k in
                    ((-.084,-.35),(-.07,.7),(-.046,1),(.043,1),(.059,.85),(.06,-.2))]
        for u,v in pairs(span(-1,1,32)):
            A,B=valance(u),valance(v)
            skin(m[DARK],A[:2],B[:2],(0,-1,sign))
            skin(m[TITANIUM],A[1:3],B[1:3],(0,-1,sign))
            skin(m[GRILLE],A[2:4],B[2:4],(0,0,sign))
            skin(m[DARK],A[3:],B[3:],(0,1,sign))
        for s in (-1,1):
            m[GRILLE].face(valance(s),(s,0,0))
            for k in (range(3) if front and not van else []):
                q=flank(z-sign*(.163+.051*k),s)
                trim(m[DARK],[q[4],q[5],q[6]],.012)
    # Louvred charge inlets sit on the actual contoured hood.
    if not van:
        for s in (-1,1):
            z0,z1 = -half+.193, a-.133
            trim(m[SEAM],[top(z,s*.79) for z in span(-half+.026,a,18)],.005)
            if not limo:
                u0,u1=(.47,.717) if truck else (.39,.655)
                for lo,hi in pairs(span(z0,z1,16)):
                    def grille(k,dy):
                        def lip(u):
                            x,y,z=top(k,u*s)
                            return (x,y+dy,z)
                        return [lip(u) for u in span(u0,u1,5)]
                    skin(m[DARK],grille(lo,.006),grille(hi,.006),(0,1,0))
                    skin(m[GRILLE],grille(lo,.006),grille(lo+.43*(hi-lo),.016),(0,1,0))
    # Multi-piece sills and shoulder crease. The door owns the moving part.
    for s,door in ((-1,left),(1,right)):
        for axle in p.axles:
            folded_arch(m,p,axle,s,flank,tall)
        for lo,hi in pairs(grid):
            if lo < f+reach or hi > r-reach:
                continue
            def shoe(z):
                x,y,_=flank(z,s)[2]
                return [(x+dx*s,y+dy,z) for dx,dy in
                        ((-.036,-.079),(.031,-.058),(.048,-.032),(.045,-.014),(.005,.025))]
            skin(m[DARK],shoe(lo),shoe(hi),(s,0,0))
            band=door if start<(lo+hi)*.5<end else m
            def line(z):
                x,y,_=flank(z,s)[6]
                return [(x+dx*s,y+dy,z) for dx,dy in
                        ((-.006,-.066),(.007,-.054),(.006,-.043),(-.003,-.037))]
            skin(band[TITANIUM if limo else GRILLE],line(lo),line(hi),(s,0,0))
    # Distinct lower air paths and a central bridge between them.
    for s in (-1,1):
        for j in range(3):
            x=s*w*(.68+j*.046)
            y=p.sill+.246
            contour(m[DARK],x,y,-half-.018,.034,.132,.012,-1,.15*s)
        if not tall:
            pts=[(s*w*u,p.sill+dy,-half-depth) for u,dy,depth in
                 ((.532,.15,.044),(.629,.299,.033),(.762,.317,.024))]
            trim(m[FORGED],pts,.021)
    if van:
        for s in (-1,1):
            # Exposed rear-door hinge straps, roof seam and latch set.
            for y in (.58,1.56,2.027):
                v=max(0,(y-p.hip)/(p.height-.09-p.hip))
                mount=half if v==0 else d+(c-d)*v+.033
                x=s*(.819-.053*v)
                tube(m[TITANIUM],(x,y-.061,mount-.007),(x,y+.061,mount-.007),.027,10)
                tube(m[GRILLE],(x-s*.145,y,mount-.004),(x,y,mount-.004),.021,8)
        trim(m[DARK],[(.054,.955,half+.022),(.054,1.164,half-.008)],.024)
        trim(m[HEAD_SEAL],[(0,1.062,half+.005),(0,1.15,d+.012),(0,2.02,c+.053),(0,2.284,c+.012)],.012)
    parts["DoorSkinL"]=sheet(left,p)
    parts["DoorSkinR"]=sheet(right,p)
    parts["Coachwork"]=sheet(m,p)
    mats=json.loads(json.dumps(MATERIALS))
    for mat in mats:
        mat["pbrMetallicRoughness"].pop("baseColorTexture",None)
    totals=write_model(OUT,p.key,parts,mats,sockets,"NightGrid / Cascadia coachworks",binary=True)
    return dict(sha256=sha256((OUT/(p.key+".glb")).read_bytes()).hexdigest(),triangles=sum(totals.values()),
                sockets=sockets,dimensions=[2*w,p.height,2*half])


def wheels():
    """Press-formed fleet rims and six-spoke rally wheels, around a common hub.
    Keep the wheel radius datum used by the existing GLTF knuckles.
    """
    from author_cinder_r9 import TYRE
    result={}
    for commercial in (True,False):
        batch=channels()
        def ring(piece,points,normal):
            def lathe(q):
                return [(x,y*cos(q),y*sin(q)) for x,y in points]
            for u,v in pairs(span(0,2*pi,56)):
                skin(batch[piece],lathe(u),lathe(v),normal(u))
        ring(TYRE,[(-.117,.344),(-.079,.359),(-.034,.359),(-.03,.354),(-.019,.354),
                   (-.015,.359),(.015,.359),(.019,.354),(.03,.354),(.034,.359),(.079,.359),(.117,.344)],
             lambda q:(0,cos(q),sin(q)))
        for s in (-1,1):
            def dish(piece,coords):
                ring(piece,[(s*x,r) for x,r in coords],lambda q:(s,.19*cos(q),.19*sin(q)))
            dish(TYRE,[(.117,.344),(.135,.32),(.145,.295),(.143,.283),(.147,.281),
                       (.145,.276),(.141,.267),(.132,.232)])
            dish(ALLOY,[(.13,.235),(.144,.231),(.144,.224),(.13,.219)])
            dish(FORGED,[(.13,.219),(.038,.215)])
            dish(TITANIUM,[(.033,.192),(.042,.187),(.042,.064)])
            dish(GRILLE,[(.119,.002),(.119,.065),(.102,.093)])
            n=12 if commercial else 6
            mat=ALLOY if commercial else FORGED
            for k in range(n):
                a=2*pi*k/n
                def spoke(depth,rad,u):
                    return (s*depth,rad*cos(a+u),rad*sin(a+u))
                for left,right in pairs([(.089,.102,.51),(.151,.129,.49 if commercial else .28),
                                          (.203,.124,.252 if commercial else .2),(.222,.131,.261)]):
                    def section(row):
                        r,x,fraction=row
                        t=pi*fraction/n
                        return [spoke(x-.02,r,-t),spoke(x,r,-t+.02),spoke(x+.004,r,0),
                                spoke(x,r,t-.02),spoke(x-.02,r,t)]
                    skin(batch[mat],section(left),section(right),(s,0,0))
                if commercial:
                    # Closed dish around a ring of stamped cooling slots.
                    low,high=a+pi*.49/n,a+pi*1.51/n
                    for u,v in pairs(span(low,high,5)):
                        def apron(t):
                            return [(s*x,r*cos(t),r*sin(t)) for x,r in ((.097,.082),(.127,.15),(.129,.158))]
                        skin(batch[ALLOY],apron(u),apron(v),(s,0,0))
            for k in range(6):
                a=pi*k/3
                y,z=.063*cos(a),.063*sin(a)
                tube(batch[ALLOY],(s*.109,y,z),(s*.13,y,z),.008,6)
            tube(batch[TITANIUM],(s*.108,0,0),(s*.143,0,0),.044,20)
        result["Commercial" if commercial else "Rally"]=surfaces_from(batch)
    mats=json.loads(json.dumps(MATERIALS))
    for mat in mats:
        mat["pbrMetallicRoughness"].pop("baseColorTexture",None)
    return write_model(OUT,"wheel_sets",result,mats,{},"NightGrid / wheel shop",binary=True)


if __name__=="__main__":
    OUT.mkdir(parents=True,exist_ok=True)
    models={p.key:author(p) for p in PROFILES}
    counts=wheels()
    models["wheel_sets"]=dict(triangles=sum(counts.values()),
                              sha256=sha256((OUT/"wheel_sets.glb").read_bytes()).hexdigest())
    (OUT/"source.json").write_text(json.dumps(models,indent=2)+"\n",encoding="utf-8",newline="\n")
    for name,item in models.items():
        print(name,item["triangles"])
