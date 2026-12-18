"""Original NightGrid motor pool trim and signwriting, lengths in metres.

The graphics are authored directly at final resolution. Atlas coordinates use
the undeformed door skin so the artwork stays put while the hinges move.
"""
from math import sin, cos, pi
import hashlib
import json
from PIL import Image, ImageDraw, ImageFont
from author_cascadia_fleet import (OUT, PROFILES, channels, pairs, span, trim, quad,
    skin, tube, contour, surfaces_from, write_model, MATERIALS, GRILLE, ALLOY, DARK, TITANIUM)
from author_cinder_r9 import R9, on_deck, FORGED, HEAD_SEAL
from author_kestrel_utility import section, bonnet, upper

FONT = OUT.parents[2]/"art/synaxis/DejaVuSansCondensed-Bold.ttf"
INK="#0e1721"
SILVER="#d9dfd9"
CYAN="#5adacb"
FIRE="#fa5a32"
OCHRE="#e3a04d"


def script():
    # 1024 px per 6 metres. Lettering reads in the direction of travel on
    # the left; the right gets its own typographic layout, never mirrored.
    for id in ("kite_rs","kestrel_s6","tor_t4","relay_c8"):
        img=Image.new("RGBA",(2048,832))
        d=ImageDraw.Draw(img)
        def poly(points,colour):
            d.polygon([(round((x+3)*2048/6),832-round(y*2048/6)) for x,y in points],colour)
        def band(x1,x2,y,h,colour,lift=0):
            poly([(x1,y),(x1,y+h),(x2,y+h+lift),(x2,y+lift)],colour)
        def text(x,y,words,height,colour,anchor="mm"):
            d.text(((x+3)*2048/6,832-y*2048/6),words,fill=colour,
                   font=ImageFont.truetype(str(FONT),round(height*2048/6)),anchor=anchor)
        if id=="kite_rs":
            band(-2,2,.182,.159,INK)
            band(-2,2,.356,.012,INK)
            text(0,.297,"K I T E     /    R S",.082,SILVER)
            for k in range(4):
                x=.312+.108*k
                poly([(x,.224),(x+.061,.224),(x+.198,.358),(x+.136,.358)],FIRE if k==0 else SILVER)
        if id=="tor_t4":
            band(-2.6,2.6,.28,.176,INK)
            band(-2.6,2.6,.462,.022,OCHRE)
            for s in [-1,1]:
                band(s*1.12,s*2.75,1.016,.098,INK)
                band(s*1.12,s*2.75,1.119,.015,OCHRE)
            text(1.65,1.07,"T 4   /   4 x 4",.079,SILVER)
            text(-1.65,1.07,"O V E R L A N D",.07,SILVER)
            text(0,.55,"T O R      /      O V E R L A N D",.071,INK)
        if id=="kestrel_s6":
            band(-2.5,2.5,.311,.146,INK)
            band(-2.5,2.5,.462,.038,CYAN)
            band(-2.5,2.5,.524,.009,SILVER)
            text(0,.691,"GRID   SERVICE",.131,SILVER)
            text(0,.605,"M O R R O W   B A Y     /     0 6",.055,CYAN)
            for k in range(3):
                x=-.82+.086*k
                poly([(x,.572),(x+.054,.572),(x+.16,.747),(x+.104,.747)],CYAN)
        if id=="relay_c8":
            # Fleet chevrons and division marking. Keep the centre seam clear.
            band(-3,3,.228,.273,INK)
            band(-3,3,.503,.054,FIRE)
            band(-3,3,.591,.007,INK)
            for s in [-1,1]:
                for i in range(3):
                    offset=.184*i
                    poly([(s*(x+offset),y) for x,y in
                          ((.195,1.474),(.349,1.474),(.536,1.69),(.349,1.902),
                           (.195,1.902),(.382,1.69))],FIRE if i==2 else INK)
                text(s*1.745,1.785,"RELAY",.382,INK)
                text(s*1.745,1.55,"C A S C A D I A    /    F R E I G H T",.075,INK)
            text(0,.755,"IH   /   042",.105,INK)
            text(0,.676,"PORT  OF  IRONHAVEN",.046,INK)
        img.save(OUT/(id+"_ink.png"),compress_level=9)

    plates=Image.new("RGB",(512,1536),INK)
    draw=ImageDraw.Draw(plates)
    for i,code in enumerate(("RS·074","LX·015","TR·406","IH·042","GS·006","V2·027","R9·809")):
        y=i*216+4
        draw.rounded_rectangle((6,y,505,y+202),21,fill=INK,outline="#93a5a7",width=6)
        draw.text((256,y+31),"C A S C A D I A",anchor="mm",fill=OCHRE,font=ImageFont.truetype(str(FONT),34))
        draw.text((256,y+122),code,anchor="mm",fill="#e6efde",font=ImageFont.truetype(str(FONT),116))
        for x in (39,473):
            for h in (28,171):
                draw.ellipse((x-7,y+h-7,x+7,y+h+7),fill="#73838a")
    plates.save(OUT/"registrations.png")


def trim_pack():
    from author_cinder_gltf import Surface
    parts={}
    materials=json.loads(json.dumps(MATERIALS))
    for mat in materials:
        mat['pbrMetallicRoughness'].pop('baseColorTexture',None)
    materials.append({"name":"Registration","pbrMetallicRoughness":{"metallicFactor":.22,"roughnessFactor":.31}})
    def add(id,m,row,y,z,w=.424):
        h=w*.397
        contour(m[HEAD_SEAL],0,y,z-.004,w+.046,h+.036,.017,1)
        contour(m[GRILLE],0,y,z,w+.024,h+.021,.015,1)
        for s in [-1,1]:
            tube(m[ALLOY],(.17*s,y+h*.51,z-.029),(.17*s,y+h*.51,z+.002),.009,8)
        plate=Surface(len(materials)-1)
        plate.face([(sx*w*.5,y+sy*h*.5,z+.003) for sx,sy in [(-1,-1),(1,-1),(1,1),(-1,1)]],
                   [(u,(216*row+v)/1536) for u,v in [(0,211),(1,211),(1,2),(0,2)]])
        parts[id]=surfaces_from(m)+[plate]

    for row,p in enumerate(PROFILES):
        m=channels()
        y=p.hip-.073-.107-.221
        # Reinforced return from the stamped recess to the plate carrier.
        for s in (-1,1):
            trim(m[FORGED],[(s*.186,y+.065,p.half-.015),(s*.186,y+.065,p.half+.02)],.016)
        add(p.key,m,row,y,p.half+.026)

    m=channels()
    for s in (-1,1):
        # Service wagon: rubber arch returns, scuff protection, roof basket,
        # tightly fitted window surrounds and the liftgate shut line.
        for axle in (-1.4,1.43):
            for a,b in pairs(span(0,pi,40)):
                def lip(t):
                    k=axle+.435*cos(t)
                    x,y,z=section(k,s)[1]
                    return [(x+dx*s,y+r*sin(t),z+r*cos(t)) for dx,r in
                            ((-.028,-.007),(.043,.008),(.061,.051),(.034,.086))]
                skin(m[HEAD_SEAL],lip(a),lip(b),(s,0,0))
        for z in (.604,1.298,1.973):
            trim(m[DARK],[section(z,s)[-1],upper(z,s)],.023)
        trim(m[HEAD_SEAL],[section(z,s)[-1] for z in span(.597,2.17,22)],.018)
        trim(m[FORGED],[upper(z,s) for z in span(-.704,2.145,18)],.022)
        for y in (1.693,1.751):
            trim(m[HEAD_SEAL],[(s*.644,y,z) for z in (-.28,1.47)],.018)
        for z in (-.28,.56,1.47):
            trim(m[HEAD_SEAL],[(s*.644,1.69,z),(s*.644,1.75,z)],.018)
        for z in (-.245,1.368):
            tube(m[FORGED],(s*.562,1.662,z),(s*.641,1.694,z),.038,10)
        for end in (-1,1):
            trim(m[DARK],[(0,.422,end*2.391),(s*.644,.422,end*2.385),
                          (s*.84,.422,end*2.263),(s*.936,.422,end*2.12)],.056)
        trim(m[HEAD_SEAL],[bonnet(z,s*.704) for z in span(-2.325,-1.176,24)],.006)
        for x in (.524,.629):
            tube(m[TITANIUM],(s*x,.416,-2.386),(s*x,.416,-2.449),.012,9)
    for z in span(-.28,1.47,7):
        tube(m[FORGED],(-.642,1.69,z),(.642,1.69,z),.023,9)
    # Liftgate trim, rear wiper and the service access handle over the plate.
    trim(m[DARK],[(-.182,.751,2.352),(-.142,.751,2.392),(.142,.751,2.392),(.182,.751,2.352)],.024)
    def backlight(u,t):
        lo,hi=bonnet(2.35,u),upper(2.145,u)
        x,y,z=(a+(b-a)*t for a,b in zip(lo,hi))
        return x,y,z+.021
    for s in (-1,1):
        trim(m[HEAD_SEAL],[backlight(.883*s,t) for t in (.14,.89)],.012)
        trim(m[HEAD_SEAL],[(s*.562,.493,2.358),(s*.562,.902,2.357),backlight(.883*s,.14)],.007)
    for t in (.152,.897):
        trim(m[HEAD_SEAL],[backlight(u,t) for u in span(-.89,.89,12)],.012)
    trim(m[DARK],[backlight(0,.081),backlight(.362,.28)],.012)
    trim(m[DARK],[backlight(u,.246+.081*u) for u in span(-.05,.71,8)],.009)
    add("kestrel_s6",m,4,.571,2.384)

    m=channels()
    # Roadster rear lamp bridge, twin exhausts and silver screen surround.
    for a,b in pairs(span(-.615,.615,28)):
        def bridge(x):
            z=2.223-.10*(x/.76)**2
            return [(x,.661,z-.028),(x,.661,z),(x,.723,z),(x,.723,z-.028)]
        skin(m[HEAD_SEAL],bridge(a),bridge(b),(0,0,1))
    for s in (-1,1):
        for j in range(2):
            exhaust(m,s*(.404+j*.124),.39,2.245,.052)
        trim(m[TITANIUM],[(s*.602,.268,2.145),(s*.54,.271,2.202),(0,.264,2.256)],.012)
        trim(m[DARK],[(0,.273,-2.245),(s*.542,.275,-2.166),(s*.698,.288,-2.08),
                      (s*.78,.304,-1.994)],.026)
        # Mount the mirror cups against a reinforced scuttle edge.
        trim(m[ALLOY],[(s*.814,.929,-.772),(s*.719,.954,-.823),(s*.63,1.31,-.512)],.014)
    add("vesper_v2",m,5,.587,2.266,.36)

    m=channels()
    for s in (-1,1):
        # Low swept carbon splitter with upturned end fences.
        def aero(t):
            x=t*.921
            back=-2.33+.249*t**4
            return [(s*x,y,back+z) for y,z in ((.147,.132),(.123,.019),(.126,-.054),(.153,-.055),(.18,.053))]
        for a,b in pairs(span(0,1,24)):
            u,v=aero(a),aero(b)
            skin(m[FORGED],u[:3],v[:3],(0,-1,0))
            skin(m[TITANIUM],u[2:4],v[2:4],(0,0,-1))
            skin(m[HEAD_SEAL],u[3:],v[3:],(0,1,0))
        for z in (-1.68,-1.601,-1.522):
            pts=[on_deck(R9,u*s,z,.009) for u in span(.731,.909,9)]
            trim(m[HEAD_SEAL],pts,.011)
        for u in (.375,.393):
            trim(m[HEAD_SEAL],[on_deck(R9,u*s,z,.002) for z in span(-2.295,-1.194,28)],.004)
        # Outboard wing endplates land on the aerofoil ends.
        wing=[(s*.819,.946,1.922),(s*.819,.974,1.922),(s*.819,1.024,2.115),
              (s*.819,1.024,2.167),(s*.819,.947,2.167)]
        inner=[(x-.014*s,y,z) for x,y,z in wing]
        m[FORGED].face(wing,(s,0,0))
        m[FORGED].face(inner,(-s,0,0))
        skin(m[FORGED],wing+[wing[0]],inner+[inner[0]],(0,1,0))
    add("cinder_r9",m,6,.462,2.349,.322)
    write_model(OUT,"finish",parts,materials,{},"NightGrid / finish shop",binary=True)


def exhaust(m,x,y,z,r):
    def edge(t):
        return [(x+cos(t)*a*r,y+sin(t)*a*r,z-d) for a,d in
                ((1.,.128),(1.,.006),(.953,0),(.799,.002),(.757,.065))]
    for a,b in pairs(span(0,pi*2,24)):
        normal=(cos(a),sin(a),0)
        skin(m[TITANIUM],edge(a)[:2],edge(b)[:2],normal)
        skin(m[ALLOY],edge(a)[1:4],edge(b)[1:4],(0,0,1))
        skin(m[DARK],edge(a)[3:],edge(b)[3:],(-normal[0],-normal[1],0))


if __name__=="__main__":
    script()
    trim_pack()
    files=["finish.glb","registrations.png"]+[p.name for p in sorted(OUT.glob("*_ink.png"))]
    (OUT/"finish.json").write_text(json.dumps({"author":"NightGrid Afterhours",
        "source":"tools/art/author_fleet_finish.py","font":"DejaVuSansCondensed-Bold",
        "license":"assets/art/synaxis/DejaVu-LICENSE.txt",
        "files":{f:hashlib.sha256((OUT/f).read_bytes()).hexdigest() for f in files}},
        indent=2)+"\n",encoding="utf-8",newline="\n")
