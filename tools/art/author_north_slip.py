"""Original North Slip fleet. Metres, forward -Z, running waterline Y=0."""
from math import sqrt
from pathlib import Path
import author_high_street as k
from author_high_street import slab, pipe, quad, skin, start, finish, turned

OUT=Path(__file__).resolve().parents[2]/"assets/models/nightgrid/north_slip"
OUT.mkdir(exist_ok=True)
k.MATS.extend([k.mat("Signal",(.95,.157,.019),.22,.23),
               k.mat("Ocean",(.018,.08,.129),.32,.19)])
STEEL,BRASS,GLASS,WOOD,WHITE,TEAL,DARK,RED,BLUE=3,4,5,6,9,10,13,15,16

def hull(name,w,l,d,h,paint):
    start()
    # Keel, chine, boot stripe, topsides, rub rail and coaming.
    stations=[(-1,.055),(-.954,.285),(-.86,.57),(-.706,.816),(-.48,.951),
              (-.259,.994),(0,1),(.33,.998),(.78,.982),(.962,.917),(1,.79)]
    old=None
    for t,beam in stations:
        rise=max(0,-t-.36)**2
        draft=d*(1-.88*max(0,-t)**5-.24*max(0,t)**6)
        sheer=h*(1+.59*rise)
        ring=[(w*.5*beam*u,y,l*.5*t) for u,y in [
            (0,-draft),(.744,-draft*.66),(.947,-draft*.06),(.96,h*.061),
            (.99,sheer*.811),(1,sheer*.87),(.981,sheer*.97),(.92,sheer),
            (.84,sheer*.995),(.83,h*.735),(.0,h*.735)]]
        if old is None:
            for s in (-1,1):
                k.m[paint].face([(x*s,y,z) for x,y,z in ring],(0,0,-1))
        else:
            for s in (-1,1):
                for j,mat in enumerate([DARK,BLUE,WHITE,paint,WHITE,DARK,STEEL,WHITE,paint,WOOD if name=="Skiff" else DARK]):
                    q=[(x*s,y,z) for x,y,z in [old[j],old[j+1],ring[j+1],ring[j]]]
                    quad(k.m[mat],*q,(0,-1,0) if j==0 else ((s,0,0) if j<6 else ((-s,0,0) if j==8 else (0,1,0))))
        old=ring
    for s in (-1,1):
        k.m[paint].face([(x*s,y,z) for x,y,z in ring],(0,0,1))

def helm(w,h,z):
    slab(STEEL,0,h,z,w,.731,.406,.073)
    slab(WHITE,0,h+.68,z,w+.07,.126,.532,.066,.02)
    slab(GLASS,0,h+.815,z,.323,.181,.074,.019)
    pipe(STEEL,(0,h+.536,z+.15),(0,h+.674,z+.432),r=.047)
    from math import cos,sin,pi
    hoop=[(.176*cos(i*pi/12),h+.671+.16*sin(i*pi/12),z+.43-.068*sin(i*pi/12)) for i in range(25)]
    pipe(DARK,*hoop,r=.019)
    for i in (0,8,16):
        pipe(BRASS,(0,h+.67,z+.43),hoop[i],r=.014)

def chair(y,z):
    turned(STEEL,0,z,[(y,.21),(y+.032,.19),(y+.058,.06),(y+.358,.06)])
    slab(DARK,0,y+.35,z,.587,.118,.51,.081,.026)
    slab(DARK,0,y+.426,z+.248,.584,.514,.088,.041,.013)
    slab(WHITE,0,y+.492,z+.292,.48,.196,.04,.018)

def rail(w,y,z0,z1):
    for s in (-1,1):
        for i in range(5):
            z=z0+(z1-z0)*i/4
            pipe(STEEL,(s*w,y,z),(s*w,y+.471,z),r=.026)
        pipe(WHITE,(s*w,y+.471,z0),(s*w,y+.471,z1),r=.036)
        pipe(STEEL,(s*w,y+.216,z0),(s*w,y+.216,z1),r=.014)

hull("Jet",1.08,3.04,.24,.32,RED)
# Saddle, hand controls, cowling, foot pads and jet nozzle.
slab(RED,0,.223,.395,.524,.321,1.425,.23,.059)
slab(DARK,0,.539,.433,.443,.141,1.28,.201,.041)
slab(RED,0,.215,-.523,.622,.49,.642,.202,.08)
slab(BLUE,0,.698,-.513,.508,.099,.426,.123,.031)
pipe(STEEL,(0,.716,-.51),(0,.926,-.243),r=.046)
pipe(STEEL,(-.38,.927,-.243),(.38,.927,-.243),r=.023)
for s in (-1,1):
    pipe(DARK,(s*.252,.927,-.243),(s*.413,.927,-.243),r=.036)
    for j in range(8):
        slab(STEEL,s*.337,.24,.085*j,.165,.021,.043)
pipe(STEEL,(0,-.062,1.46),(0,-.062,1.60),r=.099,n=20)
finish("Jet")

hull("Skiff",1.97,5.12,.38,.571,TEAL)
helm(.732,.419,-.486)
chair(.42,.47)
rail(.877,.571,-.95,1.33)
for z in (-1.54,1.585):
    slab(WOOD,0,.496,z,1.22,.123,.373,.042)
slab(STEEL,0,-.29,2.623,.288,.996,.28,.066)
slab(BLUE,0,.437,2.599,.564,.626,.622,.171,.058)
slab(WHITE,0,.807,2.6,.58,.057,.639,.179)
finish("Skiff")

hull("Cruiser",3.12,8.38,.74,.967,WHITE)
slab(WHITE,0,.69,-1.4,2.28,.739,1.677,.221,.064)
slab(BLUE,0,1.34,-1.374,2.193,.446,1.541,.207,.05)
slab(WHITE,0,1.77,-1.361,2.22,.127,1.56,.19)
helm(.78,.709,-.30)
chair(.71,.661)
rail(1.393,.96,-1.59,2.77)
for s in (-1,1):
    pipe(STEEL,(s*1.124,.722,1.657),(s*.955,2.756,1.32),r=.061)
    pipe(STEEL,(s*1.104,1.29,-.89),(s*.955,2.756,-.44),r=.061)
    slab(GLASS,s*1.03,1.68,-.111,.062,.851,.736,.02)
    slab(WHITE,s*.79,.70,2.606,.74,.451,.72,.123)
    slab(TEAL,s*.79,1.146,2.594,.784,.126,.73,.135,.03)
    for j in range(3):
        pipe(DARK,(s*1.41,.582,.34+j*.641),(s*1.561,.582,.34+j*.641),r=.116,n=18)
slab(WHITE,0,2.746,.381,2.406,.133,2.636,.262,.045)
slab(BLUE,0,2.867,.384,2.291,.077,2.481,.193)
turned(WHITE,0,.65,[(2.94,.237),(3.12,.242),(3.227,.144)])
pipe(STEEL,(.786,2.91,.804),(.786,3.731,.904),r=.017)
slab(WOOD,0,.342,4.246,2.087,.122,.434,.113)
finish("Cruiser")

hull("Surf",.62,2.35,.057,.072,TEAL)
for s in (-1,1):
    slab(WHITE,.107*s,.055,0,.021,.005,1.48)
    slab(BLUE,.134*s,-.174,.684,.026,.141,.214,.012)
slab(DARK,0,.063,.569,.324,.017,.589,.087)
finish("Surf")
print(k.write_model(OUT,"north_slip",k.parts,k.MATS,{},"NightGrid / North Slip",binary=True))
