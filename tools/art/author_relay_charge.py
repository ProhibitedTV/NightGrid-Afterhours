"""Original Morrow Bay utility canopy and double-lead charging pedestal.
Metres, +Z drive-in. Local ground datum at the flat part of the bay.
"""
import hashlib
import json
import math
from pathlib import Path
import author_high_street as k
from author_high_street import start, finish, slab, pipe, turned

OUT = Path(__file__).resolve().parents[2] / "assets/models/nightgrid/relay_charge"
OUT.mkdir(exist_ok=True)
STEEL, BRASS, GLASS, OPAL, WHITE, INK, GREEN = 3,4,5,7,9,13,15
k.MATS.append(k.mat("ChargeJade", (.012,.53,.414), .38,.239))
start()
# Cantilevered steel portal frames with shoes, haunches, outriggers and purlins.
for z in (-3.34,3.34):
    slab(STEEL,3.16,0,z,.844,.29,.731,.082,.035)
    for sign in (-1,1):
        for j in (-1,1):
            turned(BRASS,3.16+.32*sign,z+j*.239,[(.281,.044),(.354,.044)],6)
        pipe(STEEL,(3.16,.281,z+sign*.14),(3.16,3.312,z+sign*.14),
             (2.826,3.761,z+sign*.14),(-2.86,4.256,z+sign*.14),r=.117)
    slab(STEEL,3.16,.254,z,.057,3.147,.298)
    pipe(STEEL,(3.16,2.65,z),(1.777,3.831,z),r=.107)
    pipe(GREEN,(3.016,.451,z),(3.016,3.297,z),r=.027)
for x in (-2.64,-1.58,-.52,.54,1.6,2.66):
    slab(STEEL,x,4.095-.087*x,0,.1,.116,8.714,.016)
# Wrapped drip edge, maintenance access panels and light boxes.
for i in range(17):
    x=-2.94+.39*i
    slab(WHITE,x,4.19-.087*x,0,.402,.173,8.956,.017)
    slab(GLASS,x,4.364-.087*x,0,.36,.041,8.808,.012)
for z in (-4.446,4.446):
    slab(STEEL,.18,3.882,z,6.934,.573,.19,.056)
    slab(INK,.18,3.994,z,4.826,.374,.223,.038)
    slab(GREEN,.18,3.88,z,6.941,.072,.213,.033)
    pipe(STEEL,(-3.28,4.548,z),(3.63,3.943,z),r=.113)
for x in (-2.88,1.55):
    for z in (-1.86,1.86):
        for offset in (-.95,.95):
            slab(STEEL,x,4.042-.087*x,z+offset,.162,.178,.163,.028)
        slab(INK,x,3.947-.087*x,z,.25,.118,2.634,.051)
        slab(OPAL,x,3.934-.087*x,z,.179,.023,2.47,.035)
# Illuminated power cabinet with inset screen, card reader and ventilation.
x=2.692
slab(STEEL,x,.0,0,1.18,.173,1.943,.159,.033)
slab(WHITE,x,.166,0,.768,2.364,1.38,.151,.048)
slab(GREEN,x,2.35,0,.786,.172,1.387,.151,.027)
slab(INK,2.298,1.018,0,.073,1.119,1.104,.033)
slab(GLASS,2.251,1.309,0,.03,.592,.808,.013)
slab(OPAL,2.23,1.821,0,.019,.045,.68)
for j in range(5):
    slab(GREEN,2.229,1.468,(j-2)*.125,.021,.17,.085)
slab(STEEL,2.22,1.078,.303,.114,.151,.222,.032)
for k0 in range(8):
    slab(INK,2.301,.308+k0*.073,0,.047,.036,.963)
for s in (-1,1):
    # Double pendant cables with plug holsters, flexible strain reliefs and armor.
    path=[]
    for j in range(25):
        f=j/24
        path.append((2.646-.52*f,2.132-1.446*math.sin(math.pi*f)-.851*f,s*(.627+.534*math.sin(math.pi*f))))
    pipe(INK,*path,r=.049,n=10)
    pipe(STEEL,path[-1],(2.151,1.461,s*.532),(2.304,1.495,s*.503),r=.071)
    pipe(GREEN,path[-1],(2.141,1.393,s*.566),r=.078)
    turned(STEEL,2.41,s*1.43,[(0,.153),(.128,.153),(.16,.096),(.92,.096),(.985,.073)])
    turned(OPAL,2.41,s*1.43,[(.749,.098),(.845,.098)])
finish("Relay")
start()
# Embedded luminaire aisle and bay paint, excluded from the physics mesh.
for s in (-1,1):
    slab(WHITE,s*1.79,.004,0,.108,.006,8.57)
    for z in (-4.21,4.21):
        slab(WHITE,s*1.334,.004,z,.954,.006,.11)
    for j in range(9):
        slab(GREEN,s*1.992,.004,j*.883-3.52,.211,.008,.488)
    slab(WHITE,s*.96,.004,-5.79,.094,.009,1.23)
    # Flush chevron in the approach lane.
    k.quad(k.m[GREEN],(s*.524,.011,-6.345),(s*.356,.011,-6.345),
           (0,.011,-5.786),(0,.011,-5.524),(0,1,0))
finish("Paint")
counts = k.write_model(OUT,"relay_charge",k.parts,k.MATS,{},"NightGrid / Relay charging forecourt",binary=True)
manifest = {
    "author": "NightGrid Afterhours",
    "source": "tools/art/author_relay_charge.py",
    "units": "metres",
    "origin": "Original geometry using author_high_street and author_cinder_r9. No external model.",
    "finish": "scripts/high_street.gd, existing crane_gear steel maps",
    "triangles": counts,
    "glb_sha256": hashlib.sha256((OUT/"relay_charge.glb").read_bytes()).hexdigest(),
}
(OUT/"source.json").write_bytes((json.dumps(manifest,indent=2)+"\n").encode("utf-8"))
print(manifest)
