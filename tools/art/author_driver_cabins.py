"""NightGrid driver environments. Author in metres, chassis Y-up, front -Z.
Rebuild with Python 3.11 and Pillow. No installed system fonts required.
"""
from dataclasses import dataclass
from math import pi, sin, cos, exp
from hashlib import sha256
from pathlib import Path
import json

from PIL import Image, ImageDraw, ImageFont
from author_cinder_r9 import Mesh, quad, skin, tube, surfaces_from, write_model
from author_cinder_gltf import Surface

ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / "assets/models/nightgrid/driver"
FONT = ROOT / "assets/art/synaxis/DejaVuSansCondensed-Bold.ttf"


@dataclass(frozen=True)
class Cabin:
    id: str
    make: str
    series: str
    eye: tuple
    # Laminate foot and header as half-width, elevation and longitudinal station.
    foot: tuple
    header: tuple
    radius: float
    design: str
    pin: str
    kmh: int


SPECS = (
    Cabin("kite_rs","KITE","RS",(-.426,1.185,.115),(.802,.926,-1.11),(.69,1.367,-.32),.168,"rally","#ffad41",180),
    Cabin("vesper_v2","VESPER","V2",(-.4,1.121,.08),(.719,.954,-.823),(.630,1.310,-.512),.171,"classic","#f3ae68",240),
    Cabin("cinder_r9","CINDER","R9",(-.41,1.053,-.166),(.917,.831,-1.16),(.602,1.292,-.34),.165,"race","#ff4840",300),
    Cabin("regent_lx","REGENT","LX",(-.465,1.217,-.207),(.898,.960,-1.36),(.754,1.398,-.315),.18,"saloon","#d9bd8e",240),
    Cabin("kestrel_s6","KESTREL","S6",(-.52,1.336,-.232),(.99,1.04,-1.17),(.867,1.605,-.706),.185,"service","#50e4ca",180),
    Cabin("tor_t4","TOR","T4",(-.504,1.567,-.145),(.98,1.226,-1.41),(.901,1.842,-.746),.195,"trail","#ff8853",200),
    Cabin("relay_c8","RELAY","C8",(-.489,1.782,-.576),(.951,1.123,-2.28),(.911,2.327,-1.61),.19,"van","#88cef4",160),
)

GRAIN, RUBBER, METAL, SEAL, TRIM, MARK, GLOW, PAD, CLOTH, PANEL = range(10)


def finishes():
    mats = []
    for name, base, metal, rough in (
        ("Grain",(.038,.046,.057),.023,.6),
        ("Overmould",(.014,.018,.023),.0,.47),
        ("Brushed",(.36,.387,.43),.76,.32),
        ("Seal",(.006,.008,.010),.026,.88),
        ("Accent",(.17,.13,.086),.48,.29),
        ("Keycaps",(.38,.43,.46),.07,.53),
        ("RunningStrip",(.32,.65,.61),.3,.35),
        ("Bolster",(.109,.056,.038),.02,.6),
        ("Liner",(.03,.032,.034),0,.93),
        ("Instruments",(.012,.021,.027),0,.24),
    ):
        mats.append(dict(name=name,pbrMetallicRoughness=dict(baseColorFactor=[*base,1.],
                                                             metallicFactor=metal,roughnessFactor=rough)))
    return mats


def zero():
    return [Mesh() for _ in range(10)]


def seq(a,b,n):
    return [a+(b-a)*i/n for i in range(n+1)]


def pairs(points):
    return zip(points,points[1:])


def rail(m, points, radius, steps=7):
    for a,b in pairs(points):
        tube(m,a,b,radius,steps)


def perimeter(cx,cy,z,w,h,r,steps=4,skew=0):
    r = min(r,w*.47,h*.47)
    points=[]
    for i,(sx,sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for t in seq(i*pi/2,(i+1)*pi/2,steps):
            x = (w*.5-r)*sx + r*cos(t)
            y = (h*.5-r)*sy + r*sin(t)
            points.append((x+cx+skew*y,y+cy,z))
    return points


def connect(m, first, last, center, inward=False):
    sign=-1 if inward else 1
    for i,a in enumerate(first):
        b=first[i-1]
        quad(m,b,a,last[i],last[i-1],(sign*(a[0]-center[0]),sign*(a[1]-center[1]),0))


def mould(m,x,y,z,w,h,r,depth=.009,edge=.002,skew=0):
    # Bevel both the perimeter of the stamping and the transition to the face.
    edge=min(w*.13,h*.13,r*.8,depth*.62,edge)
    a=perimeter(x,y,z-depth,w,h,r,skew=skew)
    b=perimeter(x,y,z-edge,w,h,r,skew=skew)
    c=perimeter(x,y,z,w-edge*2,h-edge*2,r-edge,skew=skew)
    connect(m,a,b,(x,y))
    connect(m,b,c,(x,y))
    m.face(c,(0,0,1))
    m.face(a,(0,0,-1))


def rim(m,x,y,z,r,hole,depth=.006,n=24):
    # Turned ring. Keep the front annulus planar.
    for a,b in pairs(seq(0,2*pi,n)):
        def point(t,radius,d):
            return x+radius*cos(t),y+radius*sin(t),z-d
        quad(m,point(a,r,0),point(b,r,0),point(b,hole,0),point(a,hole,0),(0,0,1))
        for s,k in ((1,r),(-1,hole)):
            quad(m,point(a,k,0),point(a,k,depth),point(b,k,depth),point(b,k,0),(s*cos(a),s*sin(a),0))


def faceplate(surface,x,y,z,w,h,stack=False):
    v=1 if stack else 0
    surface.face([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],
                 [(0,v+1),(1,v+1),(1,v),(0,v)])


def outlet(batch,x,y,z,round_vent):
    if round_vent:
        tube(batch[SEAL],(x,y,z-.044),(x,y,z+.012),.061,24)
        rim(batch[METAL],x,y,z+.018,.062,.055,.025)
        rim(batch[TRIM],x,y,z+.019,.055,.052)
        for t in seq(0,pi*2,10)[:-1]:
            def at(k,d):
                return x+cos(t+d)*k,y+sin(t+d)*k,z+.013
            quad(batch[GRAIN],at(.014,.03),at(.054,.24),at(.054,.42),at(.014,.44),(0,0,1))
        tube(batch[METAL],(x,y,z+.014),(x,y,z+.025),.016,12)
    else:
        mould(batch[METAL],x,y,z+.006,.14,.078,.018,.04)
        mould(batch[SEAL],x,y,z+.009,.132,.069,.015)
        for dy in seq(-.025,.025,5):
            mould(batch[GRAIN],x,y+dy,z+.014,.114,.006,.002)
        mould(batch[MARK],x+.02,y,z+.02,.03,.009,.003)


def wheel(s):
    batch=zero()
    r=s.radius
    race=s.design in ("race","rally")
    classic=s.design=="classic"
    # Wrapped steering rim, including palm swells and a flattened lower arc.
    def loop(phi,theta):
        grip=exp(-((abs(cos(phi))-.96)/.11)**2)
        section=(.014 if classic else .018)+.004*grip
        rho=r+cos(theta)*section
        y=sin(phi)*rho
        if sin(phi)>.63:
            y+=(sin(phi)-.63)**2*.132
        if race and sin(phi)<-.68:
            y+=(-sin(phi)-.68)**2*(.27 if s.design=="race" else .16)
        return (rho*cos(phi),y,sin(theta)*section*1.12)
    for a,b in pairs(seq(0,pi*2,76)):
        for c,d in pairs(seq(0,pi*2,10)):
            material = RUBBER
            if abs(cos(a))<.58:
                material=PAD if classic or s.design=="saloon" else GRAIN
            if abs(a-pi/2)<.051 and race:
                material=TRIM
            quad(batch[material],loop(a,c),loop(b,c),loop(b,d),loop(a,d),
                 (cos(c)*cos(a),cos(c)*sin(a),sin(c)))
    # Inset leather seam on the near side of the wheel.
    for i,(a,b) in enumerate(pairs(seq(0,2*pi,116))):
        x,y,z=loop(a,2.21)
        u,v,w=loop(a+(b-a)*.60,2.21)
        tube(batch[TRIM],(x,y,z+.0006),(u,v,w+.0006),.00097,4)
    for sgn in (-1,1):
        # Three tapered hollow castings, keys and paddle supports.
        def section(x,h,f):
            return [(sgn*x,f+h,-.016),(sgn*x,f+h,.002),(sgn*x,f+h-.007,.009),
                    (sgn*x,f-h+.007,.009),(sgn*x,f-h,-.008),(sgn*x,f-h,-.022)]
        rows=[section(.022,.047,-.005),section(.092,.031,-.008),section(r-.005,.022,.001)]
        for a,b in pairs(rows):
            for j in range(len(a)-1):
                quad(batch[METAL if j in (1,3) or classic else GRAIN],a[j],b[j],b[j+1],a[j+1],
                     (0,1 if j<2 else -1,1 if j in (1,2,3) else .05))
        if classic:
            for dx in (.081,.112,.14):
                tube(batch[SEAL],(sgn*dx,0,.009),(sgn*dx,0,.011),.007,10)
        else:
            mould(batch[SEAL],sgn*.106,-.004,.012,.062,.037,.009)
            for j in (-1,0,1):
                x=sgn*.106+.016*j
                mould(batch[RUBBER],x,-.004,.015,.014,.026,.004)
                mould(batch[MARK],x,-.004,.016,.008,.0018,.0006,.001)
                if j==1:
                    mould(batch[MARK],x,-.004,.0162,.0018,.008,.0006,.001)
        if race:
            mould(batch[RUBBER],sgn*.135,.012,-.038,.026,.077,.012,.015,.004,-sgn*.18)
            tube(batch[RUBBER],(sgn*.117,0,-.045),(sgn*.062,0,-.02),.013,10)
        tube(batch[METAL],(sgn*.043,-.03,-.004),(sgn*.014,-r+.028,-.006),.012,10)
    if s.design in ("service","van","trail"):
        # A fourth braced spoke and the wraparound commercial horn pad.
        for sign in (-1,1):
            tube(batch[GRAIN],(sign*.044,-.022,-.016),(sign*.141,-.119,.002),.019,12)
    if classic:
        tube(batch[GRAIN],(0,0,-.032),(0,0,.018),.067,32)
        rim(batch[METAL],0,0,.023,.067,.062)
    else:
        mould(batch[SEAL],0,-.01,.019,.147,.102,.046,.055,.009)
        mould(batch[GRAIN],0,-.01,.024,.139,.093,.043,.021,.009)
        mould(batch[TRIM],0,-.044,.025,.054,.002,.0006,.001)
    rim(batch[TRIM],0,0,.031,.027,.024,.016)
    tube(batch[RUBBER],(0,0,.021),(0,0,.03),.024,24)
    # Precision inset chevron emblem.
    for sgn in (-1,1):
        rail(batch[MARK],[(sgn*.016,.009,.032),(0,-.01,.032),(sgn*.005,.004,.032)],.0017)
    return surfaces_from(batch)


def dashboard(s):
    m=zero()
    display=Surface(PANEL)
    driver,ey,ez=s.eye
    w,fy,fz=s.foot
    tw,ty,tz=s.header
    classic=s.design=="classic"
    sport=s.design in ("rally","race")
    work=s.design in ("van","service","trail")
    # Set eye relief independently of the bonnet and bulkhead rake.
    depth=.72 if work else .661
    front=ez-depth
    dial_y=ey-(.292 if work else .271)
    dial_z=front+(.169 if s.design=="race" else .033)
    if s.design=="race":
        dial_y=ey-.225
    def fascia(x):
        c=abs(x/w)
        return front-.082-.068*c**4+.036*exp(-(x/.26)**2)

    def dash(x):
        c=abs(x/w)
        zz=fascia(x)
        h=dial_y+.016-.014*c*c
        if work:
            h-=.036
        return [(x,fy-.097-.048*c**4,fz+.022),
                (x,fy-.011-.048*c**4,fz+.078),
                (x,h+.001,fz*.67+zz*.33),
                (x,h+.018,zz-.078),(x,h+.011,zz-.031),(x,h,zz-.008),
                (x,h-.022,zz+.004),(x,h-.049,zz+.009),(x,h-.074,zz+.012),
                (x,h-.087,zz+.011),(x,h-.095,zz+.006),
                (x,h-.107,zz+.005),(x,h-.139,zz+.012),
                (x,h-.234,zz+.013),(x,h-.276,zz-.006),(x,h-.31,zz-.044),
                (x,h-.44,zz-.132),(x,.19,fz+.064)]
    for a,b in pairs(seq(-w*.955,w*.955,40)):
        v,u=dash(a),dash(b)
        for i in range(len(v)-1):
            slot=GRAIN
            if i in (8,9):
                slot=METAL if work or classic else TRIM
            elif i==10:
                slot=GLOW if not classic else TRIM
            elif i in (12,13,14):
                slot=PAD
            elif i>=15:
                slot=SEAL
            quad(m[slot],v[i],u[i],u[i+1],v[i+1],(0,1 if i<5 else -.2,1 if i>2 else .1))
    # Fine french seam follows the instrument pad's radiused leading edge.
    rail(m[TRIM],[dash(x)[5] for x in seq(-w*.94,w*.94,40)],.0017,5)
    for sgn in (-1,1):
        edge=dash(w*.955*sgn)
        # Sealed end caps and demister cheeks at the foot of each A-post.
        mid=(w*.954*sgn,dial_y-.164,front-.184)
        for p,q in pairs(edge):
            m[GRAIN].face([p,q,mid],(sgn,0,0))
        lo=(sgn*(w-.018),fy-.058,fz+.044)
        for j in range(2,9):
            m[GRAIN].face([lo,edge[j],edge[j+1]],(-sgn,.3,.2))
        # Blackout gasket on the glass, padded A-pillars and weather lips.
        base=(sgn*(w-.032),fy-.056,fz+.026)
        hi=(sgn*(tw-.021),ty-.052,tz+.017)
        if classic:
            base=(sgn*w,fy,fz)
            hi=(sgn*tw,ty,tz)
        tube(m[SEAL],base,hi,.034 if not classic else .019,12)
        if not classic:
            tube(m[CLOTH],(base[0],base[1]-.043,base[2]+.026),
                 (hi[0],hi[1],hi[2]+.024),.041,14)
        for off in (.35,.62):
            x=sgn*off*w
            y=dash(x)[1][1]+.007
            rail(m[SEAL],[(x+u,y-.028*abs(x+u)**3,fz+.099) for u in (-.09,0,.09)],.008)
    # Header and roof lining. The open roadster retains its exposed hoop bay.
    if not classic:
        for a,b in pairs(seq(-1,1,20)):
            def liner(t):
                h=ty-.055-.053*t**4
                return [(tw*t,h-.026,tz-.008),(tw*t,h-.04,tz+.067),
                        ((tw+.022)*t,h+.008,tz+.154),((tw+.027)*t,h+.055,ez+.264)]
            skin(m[CLOTH],liner(a),liner(b),(0,-1,.2))
        rail(m[SEAL],[(tw*u,ty-.088-.053*u**4,tz+.014) for u in seq(-1,1,22)],.012)
    if classic:
        # Return the scuttle into the exposed chrome bottom rail.
        for a,b in pairs(seq(-.95,.95,24)):
            def leather(u):
                return [(u*w,fy-.015,fz+.005),(u*w,fy-.036,fz+.034),dash(u*w)[3]]
            skin(m[GRAIN],leather(a),leather(b),(0,1,0))
    # Deep binnacle. Soft return and a brushed edge around the screen.
    width=.312 if s.design=="race" else (.346 if sport else .335)
    h=.112 if s.design=="race" else .131
    for slot,extra,thick,rad,dz in ((SEAL,.061,.061,.044,-.019),
                                    (TRIM,.038,.038,.032,-.012),
                                    (RUBBER,.031,.031,.029,-.004)):
        mould(m[slot],driver,dial_y,dial_z+dz,width+extra,h+thick,rad,
              .246 if slot==SEAL else .018,.004)
    faceplate(display,driver,dial_y,dial_z,width,h)
    # Padded visor above the binnacle, with a turned-down front return.
    for a,b in pairs(seq(-1,1,28)):
        def visor(t):
            x=driver+t*(width*.5+.042)
            y=dial_y+.122-.058*abs(t)**6
            z=dial_z+.067-.059*t*t
            return [(x,y-.08,z-.248),(x,y-.021,z-.166),(x,y,z-.067),(x,y-.005,z-.009),
                    (x,y-.011,z),(x,y-.021,z),(x,y-.03,z-.062)]
        v,u=visor(a),visor(b)
        skin(m[GRAIN],v[:4],u[:4],(0,1,-.12))
        skin(m[TRIM],v[3:5],u[3:5],(0,1,1))
        skin(m[SEAL],v[4:],u[4:],(0,-1,1))
    # Column, stalks and the side demisters.
    wheel=(driver,ey-(.326 if work else .304),ez-.447)
    tube(m[SEAL],(driver,wheel[1]-.112,front-.123),(driver,wheel[1],wheel[2]-.016),.061,20)
    for sign in (-1,1):
        tube(m[RUBBER],(driver,wheel[1]-.039,wheel[2]-.128),
             (driver+sign*.20,wheel[1]+.026,wheel[2]-.105),.009,10)
        tube(m[GRAIN],(driver+sign*.147,wheel[1]+.008,wheel[2]-.111),
             (driver+sign*.212,wheel[1]+.031,wheel[2]-.1),.017,12)
        outlet(m,sign*w*.781,dial_y-.048,fascia(sign*w*.781)+.034,classic or sport)
    # One central stack length per body style, real vent barrels and detents.
    sx=.014 if not sport else -.009
    sy=dial_y-.074 if not work else dial_y-.09
    sz=front+.061 if not classic else front+.043
    sw=.279 if work else .259
    mould(m[SEAL],sx,sy-.094,sz-.021,sw+.077,.397,.046,.283,.012)
    mould(m[METAL],sx,sy-.095,sz-.011,sw+.055,.381,.034,.038,.005)
    mould(m[GRAIN],sx,sy-.095,sz-.004,sw+.047,.372,.033,.021,.004)
    faceplate(display,sx,sy,sz,sw,sw*.48,True)
    for j in (-1,1):
        x=sx+j*.072
        if classic:
            outlet(m,x,sy-.166,sz,True)
        else:
            mould(m[SEAL],x,sy-.112,sz+.004,.131,.057,.012)
            for y in seq(sy-.13,sy-.093,5):
                mould(m[GRAIN],x,y,sz+.009,.117,.004,.0015)
            mould(m[METAL],x,sy-.111,sz+.016,.028,.008,.003)
        x=sx+j*.112
        y=sy-.238 if classic else sy-.202
        tube(m[RUBBER],(x,y,sz-.011),(x,y,sz+.022),.027,24)
        rim(m[METAL],x,y,sz+.028,.027,.022,.012)
        rim(m[GLOW],x,y,sz+.024,.021,.018)
        mould(m[MARK],x,y+.012,sz+.028,.002,.007,.0008,.004)
    if not classic:
        for j in range(-2,3):
            x=sx+j*.031
            mould(m[RUBBER],x,sy-.2,sz+.008,.027,.029,.004)
            mould(m[GLOW if not j else MARK],x,sy-.199,sz+.01,.012,.002,.0008,.002)
    if work:
        for j in (-1,1):
            rail(m[METAL],[(sx+j*.14,sy-.042,sz-.023),(sx+j*.148,sy-.066,sz+.028),
                           (sx+j*.148,sy-.256,sz+.028),(sx+j*.13,sy-.273,sz-.016)],.009,10)
    # Stitched cockpit side console, hand rest and selector.
    tube(m[RUBBER],(0,sy-.35,sz-.106),(0,sy-.425,ez+.491),.133,18)
    mould(m[PAD],0,sy-.373,ez+.067,.231,.115,.043,.358,.012)
    rail(m[METAL],[(0,sy-.302,sz+.216),(0,sy-.245,sz+.193),(0,sy-.192,sz+.252)],.019)
    mould(m[RUBBER],0,sy-.192,sz+.285,.066,.068,.024,.089,.011)
    for j in (-1,1):
        # Satin pad, passenger trim and a restrained stitch line.
        for t in range(23):
            x=(.208+t*.019)*j
            y=dash(x)[6][1]-.004
            tube(m[MARK],(x,y,fascia(x)+.007),(x+j*.012,y,fascia(x+j*.012)+.007),.00086,4)
    return surfaces_from(m)+[display],wheel


def mirror(s,side):
    # Flared lip and recessed, lightly convex glass, local to the moving door.
    m=zero()
    half,y,z={
        "race":(1.024,.925,-.859), "classic":(.976,.996,-.534),
        "rally":(.977,1.026,-.664), "saloon":(1.06,1.077,-.904),
        "trail":(1.142,1.343,-.959), "service":(1.14,1.172,-.954),
        "van":(1.11,1.571,-1.333),
    }[s.design]
    tall=s.design in ("trail","service","van")
    w=.259 if tall else .244
    h=.18 if tall else .134
    def shell(scale,back):
        result=[]
        for x,v,d in perimeter(0,0,back,w*scale,h*scale,.052*scale,7):
            result.append((side*(half+x),y+v+.092*x,z+d+.23*x))
        return result
    layers=[shell(k,d) for k,d in ((.39,-.065),(.74,-.035),(.95,.02),
             (1,.072),(.983,.103),(.934,.114),(.841,.113),(.815,.104))]
    for i,(a,b) in enumerate(pairs(layers)):
        mat=RUBBER if i<3 or i>=5 else (TRIM if i==4 else GRAIN)
        for j,u in enumerate(a):
            n=(u[0]-half*side,u[1]-y,.016 if i<4 else .090)
            quad(m[mat],a[j-1],u,b[j],b[j-1],n)
    # The camera sees the road behind. Mirror the U coordinate optically.
    uvs=[(.5-(x-side*half)/(w*.82),.5-(v-y-.092*(side*x-half))/(h*.82)) for x,v,_ in layers[-1]]
    m[PAD].face(layers[-1],(-side*.23,0,1),uvs=uvs)
    return surfaces_from(m)


def wipers(s):
    # Both low-profile blades pivot from the same lower cowl rail. Godot
    # drives each sweep in its own tangent plane, with a small contact offset.
    m=zero()
    reach=min(.69,s.foot[0]*.79)
    tube(m[RUBBER],(0,0,-.018),(0,0,.014),.019,12)
    rail(m[GRAIN],[(0,0,.007),(.068,.006,.024),(reach*.53,.026,.024),(reach*.62,.01,.007)],.007)
    tube(m[SEAL],(reach*.26,.014,0),(reach,.014,0),.009,8)
    tube(m[METAL],(reach*.30,.016,.006),(reach*.965,.016,.006),.0028,6)
    return surfaces_from(m)


def bake():
    DEST.mkdir(exist_ok=True)
    counts={}
    for s in SPECS:
        dash,pivot=dashboard(s)
        parts={"Fascia":dash,"Handwheel":wheel(s),"Blade":wipers(s),
               "MirrorL":mirror(s,-1),"MirrorR":mirror(s,1)}
        anchors={"Eye":s.eye,"ScreenFoot":s.foot,"Header":s.header}
        counts[s.id]=write_model(DEST,s.id,parts,finishes(),anchors,"Afterhours / cabin shop",
                                 pivots={"Handwheel":pivot},binary=True)
        print(s.id,counts[s.id])
    paint_atlas()
    sources=sorted(DEST.glob("*.glb"))+[DEST/"instruments.png",DEST/"grain.png",DEST/"deck.png"]
    manifest={"source":"tools/art/author_driver_cabins.py","units":"metres","counts":counts,
              "font":"assets/art/synaxis/DejaVuSansCondensed-Bold.ttf",
              "licence":"assets/art/synaxis/DejaVu-LICENSE.txt",
              "files":{p.name:sha256(p.read_bytes()).hexdigest() for p in sources}}
    (DEST/"source.json").write_text(json.dumps(manifest,indent=2)+"\n",encoding="utf-8",newline="\n")


def paint_atlas():
    """Printed dials, surface decals and a signed tangent-space grain map."""
    import numpy as np
    page=Image.new("RGB",(2048,2048),"#040910")
    draw=ImageDraw.Draw(page)
    paper="#edf3ec"
    grey="#8699a2"
    def text(x,y,line,size,color=paper):
        font=ImageFont.truetype(str(FONT),size)
        draw.text((x,y),line,font=font,fill=color,anchor="mm")
    def line(points,color,width=2):
        draw.line(points,fill=color,width=width)
    for i,s in enumerate(SPECS):
        x=i%2*1024
        y=i//2*448
        pin=s.pin
        trail=s.design in ("service","van","trail")
        for cx,label,max_value in ((224,"KM/H",s.kmh),(800,"RPM   ×1000",8)):
            mx=x+cx
            my=y+228
            def dot(t,r):
                return mx+cos(t)*r,my+sin(t)*r
            # Markers line up with the true shader mapping over 270 degrees.
            n=8 if cx==800 else max_value//20
            for k in range(n*5+1):
                t=pi*(.75+1.5*k/(n*5))
                tint="#fa513f" if cx==800 and k>=33 else (pin if k%5==0 else grey)
                line([dot(t,157 if k%5==0 else 171),dot(t,182)],tint,5 if k%5==0 else 2)
                if k%5==0:
                    text(*dot(t,130),str(round(max_value*k/(n*5))),25 if n<14 else 22,tint if k>32 else paper)
            for r in (188,193,202):
                draw.arc((mx-r,my-r,mx+r,my+r),135,405,pin if r==193 else "#34414f",3)
            text(mx,my+101,label,23,grey)
            if trail:
                line([(mx-102,my+166),(mx+102,my+166)],pin,5)
        text(x+512,y+48,s.make,35,pin)
        text(x+512,y+90,s.series,22,grey)
        line([(x+418,y+119),(x+606,y+119)],grey,2)
        text(x+512,y+273,"KM/H",24,grey)
        text(x+453,y+319,"GEAR",23,grey)
    # 0..9, R, N, separator. Values are live in the shader.
    for k,glyph in enumerate("0123456789RN:"):
        text(64+128*k,1910,glyph,185)
    text(1854,1842,"BRAKE",64,"#ff594a")
    text(1854,1930,"LIGHTS",52,paper)
    text(1854,2002,"WET",53,"#70d2fa")
    page.save(DEST/"instruments.png")
    # A small second page holds fixed deck artwork, with clock and
    # animated drive-load metering left blank for the actual state.
    stack=Image.new("RGB",(1024,1024),"#091218")
    draw=ImageDraw.Draw(stack)
    for i,s in enumerate(SPECS):
        x=i%2*512
        y=i//2*256
        line([(x+16,y+15),(x+496,y+15)],s.pin,3)
        text(x+134,y+50,s.make+"   /   "+s.series,25,s.pin)
        text(x+406,y+49,"LOCAL",20,grey)
        text(x+115,y+153,"ENGINE    RPM",19,grey)
        text(x+392,y+155,"0    2    4    6    8",19,grey)
        for k in range(40):
            u=x+24+k*11.7
            line([(u,y+187),(u,y+226)],"#263e4d",7)
    stack.save(DEST/"deck.png")
    rng=np.random.default_rng(3054)
    z=rng.normal(size=(256,256))
    z+=.64*(np.roll(z,1,0)+np.roll(z,1,1))
    a,b=np.roll(z,1,1)-np.roll(z,-1,1),np.roll(z,1,0)-np.roll(z,-1,0)
    unit=np.stack([a,b,np.full_like(a,6.)],axis=2)
    unit/=np.linalg.norm(unit,axis=2,keepdims=True)
    Image.fromarray(np.round(127.5*(unit+1)).astype("uint8")).save(DEST/"grain.png")


if __name__=="__main__":
    bake()
