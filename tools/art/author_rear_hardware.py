"""Rear surfacing for NightGrid's seven original city demonstrators.

Metres, Y up and +Z aft. A curved stamped face carries the light rail,
while the lower return is profiled for the duty of each chassis.
"""
from hashlib import sha256
from math import cos, pi, sin
import json

from author_cascadia_fleet import (OUT, PROFILES, channels, pairs, span, trim, skin, quad,
    tube, sheet, surfaces_from, write_model, MATERIALS, GRILLE, ALLOY, DARK, TITANIUM)
from author_cinder_r9 import TAIL, FORGED, HEAD_SEAL


def shoulder(m, position, path, xmin, xmax, materials, steps=36):
    """Sweep an open or closed local section along the end curvature."""
    def at(x):
        return [position(x,h,z) for h,z in path]
    for a,b in pairs(span(xmin,xmax,steps)):
        left,right=at(a),at(b)
        for j,material in enumerate(materials):
            dy=path[j+1][0]-path[j][0]
            dz=path[j+1][1]-path[j][1]
            quad(m[material],left[j],right[j],right[j+1],left[j+1],(0,-dz,dy))
    for x,s in ((xmin,-1),(xmax,1)):
        m[materials[0]].face(at(x),(s,0,0))


def stop_rail(m,position,half,segments):
    # A crushed rubber seal, extruded alloy hood, and deeply recessed
    # individual prismatic light pipes. Brake material is switched by car.
    shoulder(m,position,[(-.028,-.024),(-.027,.011),(-.021,.022),(.019,.022),
                         (.026,.019),(.029,.006),(.029,-.024)],
             -half,half,[HEAD_SEAL,FORGED,HEAD_SEAL,FORGED,TITANIUM,HEAD_SEAL],16)
    for i in range(segments):
        a=-half+.015+(half-.015)*2*i/segments
        b=-half+.015+(half-.015)*2*(i+1)/segments
        def bead(x):
            return [position(x,h,d) for h,d in
                    ((-.014,.021),(-.011,.027),(.006,.03),(.014,.025),(.015,.021))]
        skin(m[TAIL],bead(a+.002),bead(b-.002),(0,0,1))


def bumper(m,position,width,work,sport):
    if work:
        profile=[(-.122,-.055),(-.107,.021),(-.084,.071),(-.054,.088),(.028,.093),
                 (.048,.087),(.059,.063),(.064,.018),(.061,-.045)]
    else:
        profile=[(-.106,-.049),(-.101,.022),(-.092,.046),(-.076,.051),(-.057,.034),
                 (.029,.009),(.048,.019),(.059,.013),(.065,-.033)]
    shoulder(m,position,profile,-width,width,
             [HEAD_SEAL,FORGED,TITANIUM if not sport else GRILLE,FORGED,
              GRILLE if work else HEAD_SEAL,FORGED,DARK,DARK])
    if work:
        # Ribbed load step with forged recovery eyes below.
        for k in range(-14,15):
            x=width*k/17
            tube(m[DARK],position(x,.063,.008),position(x,.062,.067),.006,6)
        for side in (-1,1):
            x=side*width*.627
            trim(m[TITANIUM],[position(x+u,v,d) for u,v,d in
                ((-.047,-.087,.033),(-.046,-.116,.083),(-.035,-.134,.107),
                 (.035,-.134,.107),(.046,-.116,.083),(.047,-.087,.033))],.012)
    else:
        # Central strakes follow the rolled lower section; corner ducts
        # terminate in separate, shaded vanes, leaving room for the plate.
        for x in span(-.296,.296,5 if sport else 3):
            def fin(u):
                return [position(u,h,d) for h,d in ((-.051,.023),(-.079,.067),(-.118,.071),
                                                   (-.119,-.062),(-.065,-.092))]
            a,b=fin(x-.007),fin(x+.007)
            m[FORGED].face(a,(-1,0,0))
            m[FORGED].face(b,(1,0,0))
            skin(m[FORGED],a+[a[0]],b+[b[0]],(0,0,1))
        for side in (-1,1):
            low,high=sorted([side*width*.53,side*width*.92])
            for t in range(3):
                y=.016-t*.024
                shoulder(m,position,[(y-.012,.012),(y-.003,.047),(y+.003,.047),(y+.006,.009)],
                         low,high,[GRILLE,FORGED,GRILLE],8)


def release():
    assets={}
    for p in PROFILES:
        m=channels()
        truck=p.key=="tor_t4"
        van=p.key=="relay_c8"
        hatch=p.key=="kite_rs"
        def pos(x,h,d):
            q=x/p.width
            return x,p.sill+.115+h+.033*q**4,p.half+d+.034*(1-q*q)
        bumper(m,pos,p.width*(.887 if truck or van else .851),truck or van,hatch)
        # Form the plate recess with two drafted cheeks. A light brow above
        # the plate joins the shoulder creases, with a darker shut line below.
        y=p.hip-.401
        for s in (-1,1):
            def cheek(t):
                x=s*(.243+.097*t)
                h=y+.09-.194*t
                return [(x+s*w,h,p.half+d) for w,d in
                        ((-.007,-.007),(.002,.022),(.011,.025),(.027,-.008))]
            for a,b in pairs(span(0,1,5)):
                skin(m[GRILLE],cheek(a),cheek(b),(0,0,1))
            def fold(t):
                x=s*(.326+.39*t)
                h=y-.104+.071*t*t
                return [(x,h+dh,p.half+d) for dh,d in
                        ((-.014,-.006),(-.003,.018),(.002,.022),(.011,-.004))]
            for a,b in pairs(span(0,1,10)):
                skin(m[FORGED],fold(a),fold(b),(0,0,1))
        shoulder(m,lambda x,h,d:(x,y+.108+h,p.half+d),[(-.012,-.009),(-.011,.044),
                 (.001,.049),(.009,.039),(.012,-.007)],-.263,.263,
                 [HEAD_SEAL,FORGED,ALLOY,DARK],12)
        # The main lamps occupy the rear corners. Continue the black reveal
        # across the car, with a short centre brake optic above the plate.
        def stop(x,h,d):
            return x,p.hip-.179+h+.05*x*x,p.half+.021+d
        stop_rail(m,stop,.195 if truck else (.209 if van else .244),11 if truck else 16)
        if not (truck or van):
            def lip(x,h,d):
                return x,p.hip-.031+h-.053*abs(x/p.width)**3,p.half+d
            shoulder(m,lip,[(-.021,-.078),(-.021,.022),(-.001,.049),(.004,.048),
                            (.012,.03),(.007,-.016),(-.007,-.078)],-.672,.672,
                     [DARK,FORGED,TITANIUM,FORGED,FORGED,DARK])
        assets[p.key]=sheet(m,p)
    for key in ("kestrel_s6","vesper_v2","cinder_r9"):
        m=channels()
        if key=="kestrel_s6":
            def wagon(x,h,d):
                return x,.329+h+.037*x*x,2.35-.042*(1-abs(x)**3)+d
            bumper(m,wagon,.842,True,False)
            # Rear glass inclines from deck up to the roof.
            stop_rail(m,lambda x,h,d:(x,1.475+h,2.19-.31*h+d),.253,18)
        if key=="vesper_v2":
            stop_rail(m,lambda x,h,d:(x,.696+h,2.223-.17*x*x+d),.185,12)
            # Short undertray between the four polished exhaust outlets.
            shoulder(m,lambda x,h,d:(x,.28+.067*x*x+h,2.191-.16*x*x+d),
                     [(-.024,-.154),(-.026,.042),(-.02,.047),(.0,.053),(.027,-.056)],
                     -.667,.667,[GRILLE,TITANIUM,FORGED,DARK])
        if key=="cinder_r9":
            # Tie a blade stop lamp into the wing, with a composite return.
            stop_rail(m,lambda x,h,d:(x,.989+h,2.137+d),.341,23)
            for s in (-1,1):
                for i in range(4):
                    y=.293+i*.036
                    shoulder(m,lambda x,h,d:(x,y+.075*x*x+h,2.334-.239*abs(x)**2.65+d),
                             [(-.013,-.113),(-.011,.009),(-.006,.017),(.002,.018),(.013,-.076)],
                             *sorted((s*.528,s*.764)),[HEAD_SEAL,FORGED,GRILLE,HEAD_SEAL],7)
        assets[key]=surfaces_from(m)
    materials=json.loads(json.dumps(MATERIALS))
    for mat in materials:
        mat["pbrMetallicRoughness"].pop("baseColorTexture",None)
    materials[TAIL]["name"]="StopRail"
    totals=write_model(OUT,"rear_hardware",assets,materials,{},"NightGrid / rear panel studio",binary=True)
    file=OUT/"rear_hardware.glb"
    info={"source":"tools/art/author_rear_hardware.py","author":"NightGrid Afterhours",
          "units":"metres","counts":totals,"sha256":sha256(file.read_bytes()).hexdigest()}
    (OUT/"rear_hardware.json").write_text(json.dumps(info,indent=2)+"\n",encoding="utf-8",newline="\n")
    print(totals)


if __name__=="__main__":
    release()
