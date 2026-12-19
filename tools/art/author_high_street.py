"""Original Cascadia high street and public rooms. Y up, metres, +Z frontage.
Use shared glTF writer and triangle validation. UV projection in world units.
"""
from math import sin, cos, pi
from pathlib import Path
import hashlib
import json
from author_cinder_r9 import Mesh, quad, skin, tube, surfaces_from, write_model

OUT=Path(__file__).resolve().parents[2]/"assets/models/nightgrid/high_street"
BRICK,STONE,ROOF,STEEL,COPPER,GLASS,WOOD,LIT,VELVET,CERAMIC,CANVAS,SAGE,BERRY,DARK=range(14)
def mat(label,color,m,r):
    return {"name":label,"pbrMetallicRoughness":{"baseColorFactor":[*color,1.],
        "metallicFactor":m,"roughnessFactor":r}}
MATS=[
 mat("Kiln",(.37,.151,.09),.02,.9),mat("Plaster",(.57,.55,.47),.02,.81),
 mat("Slate",(.081,.125,.136),.07,.65),mat("Gunmetal",(.048,.074,.082),.63,.33),
 mat("OldBrass",(.68,.34,.144),.83,.32),mat("BlueGlass",(.055,.117,.16),.39,.15),
 mat("Oak",(.34,.153,.065),.0,.55),mat("Opal",(.88,.54,.24),.02,.32),
 mat("Upholstery",(.087,.124,.128),.01,.76),mat("Enamel",(.81,.8,.66),.02,.26),
 mat("Awning",(.048,.245,.229),.01,.64),mat("Sage",(.17,.353,.168),.0,.53),
 mat("Sienna",(.53,.075,.032),.05,.45),mat("Shadow",(.012,.016,.021),.0,.89)]
MATS.append(mat('Laminated',(.14,.244,.31),.09,.13))
parts={}
def start():
    global m
    m=[Mesh() for _ in MATS]
def finish(name):
    parts[name]=surfaces_from(m)

def arc(n=10):
    return [2*pi*j/n for j in range(n)]
def perimeter(x,z,w,d,r,n=3):
    pts=[]
    for k,(a,b) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for j in range(n+1):
            t=(k+j/n)*pi*.5
            pts.append((x+a*(w*.5-r)+cos(t)*r,z+b*(d*.5-r)+sin(t)*r))
    return pts
def loft(c,rows,cap=True):
    for l,h in zip(rows,rows[1:]):
        for i in range(len(l)):
            x,y,z=l[i];a,b,d=l[i-1]
            quad(m[c],l[i-1],l[i],h[i],h[i-1],(z-d,0,a-x))
    if cap:
        m[c].face(rows[0],(0,-1,0))
        m[c].face(rows[-1],(0,1,0))
def slab(c,x,y,z,w,h,d,r=.0,edge=0):
    # Straight sections are sash profiles, rails, spandrels and masonry.
    if r==0:
        pts=[(x+sx*w*.5,z+sz*d*.5) for sx,sz in ((1,1),(-1,1),(-1,-1),(1,-1))]
        loft(c,[[(a,b,j) for a,j in pts] for b in (y,y+h)])
        return
    edge=min(edge,r*.75,h*.44)
    rows=[]
    for dy,inset in ([(0,edge),(edge,0),(h-edge,0),(h,edge)] if edge else [(0,0),(h,0)]):
        rows.append([(a,y+dy,j) for a,j in perimeter(x,z,w-2*inset,d-2*inset,r-inset)])
    loft(c,rows)
def turned(c,x,z,profile,n=12):
    loft(c,[[(x+cos(a)*r,y,z+sin(a)*r) for a in arc(n)] for y,r in profile])
def pipe(c,*pts,r=.024,n=8):
    for a,b in zip(pts,pts[1:]):
        tube(m[c],a,b,r,n)
def profile(c,points,x0,x1):
    a,b=[[(x,y,z) for y,z in points] for x in (x0,x1)]
    for i,(y,z) in enumerate(points):
        t,u=points[i-1]
        quad(m[c],a[i-1],a[i],b[i],b[i-1],(0,z-u,t-y))
    m[c].face(a,(-1,0,0));m[c].face(b,(1,0,0))

def lamp(y,drop):
    start()
    turned(STEEL,0,0,[(y-drop+.22,.054),(y-drop+.31,.042),(y-.08,.013),(y-.072,.129),(y,.129)])
    turned(COPPER,0,0,[(y-drop+.051,.314),(y-drop+.074,.314),(y-drop+.26,.088),(y-drop+.31,.066)],24)
    turned(LIT,0,0,[(y-drop,.113),(y-drop+.012,.168),(y-drop+.059,.286)],20)
    finish("Pendant")

def counter():
    start()
    slab(STEEL,0,0,0,4.03,.135,.857,.13,.013)
    slab(WOOD,0,.119,0,4.17,.84,.97,.14,.016)
    slab(COPPER,0,.158,0,4.20,.029,.995,.151)
    for j in range(-19,20):
        slab(STEEL,j*.097,.201,.484,.052,.678,.045,.008)
    slab(COPPER,0,.874,0,4.215,.022,1.009,.158)
    slab(STONE,0,.932,0,4.44,.118,1.17,.18,.015)
    for j in (-1.71,-.60,.60,1.71):
        pipe(STEEL,(j,.24,.477),(j,.19,.651),r=.026)
    pipe(COPPER,(-1.82,.19,.65),(1.82,.19,.65),r=.031,n=16)
    finish("Till")
    start()
    turned(STEEL,0,0,[(0,.33),(.028,.33),(.062,.25),(.09,.082),(.764,.062),(.823,.285)],24)
    slab(WOOD,0,.81,0,1.58,.105,1.26,.23,.019)
    slab(COPPER,0,.867,0,1.585,.013,1.265,.235)
    finish("Table")
    start()
    for s in (-1,1):
        pipe(STEEL,(s*.256,.0,.274),(s*.219,.432,.193),(s*.219,.432,-.178),(s*.254,0,-.253),r=.029)
        pipe(COPPER,(s*.212,.42,-.18),(s*.217,.693,-.28),(s*.187,.831,-.318),r=.021)
    slab(VELVET,0,.418,0,.61,.125,.603,.106,.032)
    loft(VELVET,[[(x,y,z) for x,z in perimeter(0,d,w,.121,.055)]
                 for y,d,w in [(.57,-.224,.535),(.605,-.242,.607),(.851,-.315,.607),(.899,-.317,.556)]])
    finish("Seat")

def counterwall():
    start()
    # Millwork runs from the wall to the rear edge of each stock board.
    slab(WOOD,0,.0,0,2.85,.891,.71,.056)
    for u in [-.923,0,.923]:
        slab(STEEL,u,.097,.355,.845,.688,.035)
        slab(WOOD,u,.145,.378,.755,.587,.023)
        pipe(COPPER,(u-.115,.661,.416),(u+.115,.661,.416),r=.019)
    slab(STONE,0,.88,0,2.94,.082,.784,.061,.01)
    for x in [-1.369,1.369]:
        slab(STEEL,x,.936,-.219,.081,2.34,.184)
    for i in range(4):
        y=.986+.571*i
        slab(WOOD,0,y,0,2.818,.063,.608)
        slab(COPPER,0,y+.031,.309,2.823,.033,.022)
        slab(LIT,0,y-.018,.13,2.58,.019,.047)
        for j in range(-7,8):
            if (i*11+j)%5==2:continue
            h=.225+.026*((j*7+i*3)%5)
            turned((SAGE,BERRY,CERAMIC,GLASS)[(i+j)%4],.163*j,.064,[(y+.063,.053),(y+h,.054),
                        (y+h+.051,.023),(y+h+.132,.021)],8)
            turned(COPPER,.163*j,.064,[(y+h+.126,.024),(y+h+.149,.024)],8)
    finish("Backbar")

def provisions():
    start()
    for s in [-1,1]:
        for d in [-1,1]:
            pipe(STEEL,(s*1.181,0,d*.505),(s*1.181,1.85,d*.505),r=.042)
    slab(STEEL,0,.028,0,2.48,.19,1.144,.065)
    for i in range(4):
        y=.21+i*.466
        slab(WOOD,0,y,0,2.55,.061,1.18)
        for s in [-1,1]:
            slab(COPPER,0,y+.049,s*.581,2.55,.061,.026)
            for j in range(-4,5):
                x=.249*j
                h=.23+.03*((j+3*i)%4)
                if i==3:
                    turned((SAGE,BERRY)[j%2],x,s*.28,[(y+.062,.053),(y+.13,.116),(y+.22,.094),(y+.253,.036)],8)
                else:
                    turned((SAGE,BERRY,CERAMIC,CANVAS)[(i+j)%4],x,s*.312,
                        [(y+.061,.074),(y+.076,.088),(y+h,.088),(y+h+.026,.079)],8)
                    turned(CERAMIC,x,s*.312,[(y+.102,.089),(y+.172,.089)],8)
    finish("Market")
    start()
    for s in (-1,1):
        for d in (-1,1):
            pipe(STEEL,(s*1.02,0,d*.45),(s*1.02,.761,d*.45),r=.048)
        pipe(STEEL,(-1.02,.208,.45*s),(1.02,.208,.45*s),r=.035)
        pipe(STEEL,(-.84,.715,.585*s),(-.84,1.033,.585*s),(.67,1.033,.585*s),(.67,.714,.585*s))
    slab(STEEL,0,.626,0,2.59,.101,1.173,.109)
    slab(CERAMIC,0,.721,0,2.56,.162,1.152,.129,.026)
    slab(CANVAS,-.9,.878,0,.459,.133,.867,.136,.041)
    pipe(STEEL,(1.12,.68,0),(1.12,2.272,0),(.91,2.272,0),r=.024)
    turned(LIT,.91,0,[(2.125,.152),(2.185,.156),(2.282,.052)])
    finish("Cot")

def workshop():
    start()
    for s in (-1,1):
        for t in (-1,1):
            slab(STEEL,s*1.078,0,t*.424,.093,.946,.093)
        pipe(STEEL,(s*1.078,.161,-.425),(s*1.078,.161,.425),r=.046)
        slab(STEEL,s*1.096,.975,-.442,.064,1.09,.065)
    slab(WOOD,0,.91,0,2.37,.09,1.064,.04)
    slab(STEEL,0,1.06,-.453,2.25,.94,.045)
    for j in range(9):
        x=(j-4)*.221
        pipe(COPPER,(x,1.762,-.404),(x,1.774,-.359),(x,1.821,-.359),r=.015)
        pipe(CERAMIC,(x,1.8,-.371),(x,1.42-(j%3)*.08,-.371),r=.021)
        pipe(STEEL,(x-.043,1.42-(j%3)*.08,-.371),(x+.043,1.42-(j%3)*.08,-.371),r=.028)
    slab(STEEL,0,2.014,-.25,2.37,.079,.524)
    slab(LIT,0,1.982,-.147,2.167,.035,.171)
    for j in range(3):
        slab(CANVAS,.537,.171+j*.23,0,.942,.212,.84,.047)
        pipe(STEEL,(.315,.29+j*.23,.438),(.784,.29+j*.23,.438),r=.026)
    finish("Bench")
    start()
    # Cast sleds, raked back and separate slats. Actual seat top at 464 mm.
    for s in (-1,1):
        x=s*.711
        pipe(STEEL,(x,0,-.219),(x,.373,-.24),(x,.373,.238),(x,0,.197),r=.046)
        pipe(STEEL,(x,.36,-.239),(x,.899,-.365),r=.042)
        pipe(STEEL,(x,.041,.201),(x,.041,-.223),r=.052)
        pipe(COPPER,(x,.366,.182),(x,.637,.182),(x,.66,-.299),r=.024)
    for j in range(6):
        slab(WOOD,0,.407,.23-j*.084,1.669,.057,.072,.015)
    for j in range(4):
        slab(WOOD,0,.534+j*.088,-.231-.021*j,1.669,.072,.057,.012)
    finish("BenchSeat")

def coffer():
    start()
    # Flanged ceiling joists carry fitted ventilation and conduit.
    for j in range(-2,3):
        z=j*4.18
        for h in (4.746,5.01):
            slab(STEEL,0,h,z,15.43,.065,.221)
        slab(STEEL,0,4.805,z,15.427,.213,.068)
        for s in (-1,1):
            slab(COPPER,s*7.368,4.67,z,.621,.086,.305)
            pipe(STEEL,(s*7.56,4.133,z),(s*6.963,4.802,z),r=.056)
    for s in (-1,1):
        for i in (0,1,2):
            x=s*(3.046+.166*i)
            pipe(COPPER if i==2 else STEEL,(x,4.692,-8.75),(x,4.692,8.75),r=.057)
        for z in (-5.32,2.56,6.17):
            x=s*2.323
            slab(STEEL,x,4.934,z,1.14,.149,.714)
            for k in range(10):
                slab(ROOF,x,4.89,z+(k-4.5)*.057,1.02,.076,.031)
        slab(STEEL,s*4.55,4.88,-1.,3.041,.204,.647)
        slab(LIT,s*4.55,4.863,-1.,2.892,.033,.529)
        for k in range(-5,6):
            slab(STEEL,s*4.55+.244*k,4.838,-1.,.018,.051,.616)
    finish("Coffer")

def vitrine(x):
    # Non-enterable shops have a 66 cm-deep, glazed, enclosed window
    # vitrine. Closed goods and lower shutters sit behind the glazing.
    slab(STEEL,x,.503,2.557,3.286,2.298,.123)
    slab(WOOD,x,.52,2.932,3.132,.143,.684)
    for s in (-1,1):
        slab(STEEL,x+s*1.519,.548,2.942,.068,2.116,.731)
    slab(LIT,x,2.538,2.962,2.729,.039,.077)


def display(x,i,style):
    vitrine(x)
    for shelf in range(2):
        h=.663+.657*shelf
        if shelf:
            slab(WOOD,x,h-.055,2.968,2.997,.055,.506)
        for k in range(-3,4):
            offset=x+k*.374
            tint=(BERRY,WOOD,SAGE,CANVAS,CERAMIC)[(k*2+i+shelf)%5]
            if (k+3*shelf-i)%6==0:
                continue
            if style=="Arcade" and shelf==0:
                turned(tint,offset,2.926,[(h,.101),(h+.172,.151),(h+.274,.095),(h+.323,.055)],8)
            else:
                ht=.19+.069*((k*7+i+3*shelf)%5)
                slab(tint,offset,h,2.936,.321,ht,.35)
                slab(CERAMIC,offset,h+.067,3.115,.132,.072,.014)
    for j in range(3+(i+len(style))%4):
        slab(WOOD if style=="Lodge" else STEEL,x,2.523-j*.086,3.184,2.894,.052,.073)

def arch(x,z,w,y0):
    def arch_at(a):
        u=x+cos(a)*w
        y=y0+sin(a)*.737
        return [(u,y,z-.38),(u,y,z),(u,y+.097,z+.028),(u,3.74,z+.028),(u,3.74,z-.38)]
    for j in range(16):
        a,b=[arch_at(k*pi/16) for k in (j,j+1)]
        skin(m[STONE],a[:2],b[:2],(0,-1,0))
        skin(m[STONE],a[1:4],b[1:4],(0,0,1))
        quad(m[STONE],a[0],a[-1],b[-1],b[0],(0,0,-1))
    for s in (-1,1):
        slab(STONE,x+s*(w+.127),0,z-.181,.269,y0+.141,.389,.035)
        slab(STONE,x+s*(w+.127),0,z-.181,.381,.406,.521,.057,.025)

def ground_floor(style, window=display):
    """Shared street datum, including the complete shop return and fascia."""
    start()
    warm=style=="Arcade"
    timber=style=="Lodge"
    skinmat=STONE if warm else (WOOD if timber else BRICK)
    # Each bay includes opaque reveals, a set-back shop window and deep soffit.
    slab(STONE,0,-.89,-.33,13.61,.984,8.54)
    slab(skinmat,0,.08,-1.071,13.6,3.71,7.058)
    slab(STEEL,0,2.674,2.781,13.6,1.041,.738)
    for j in range(5):
        slab(skinmat,-6.658+3.329*j,.081,2.746,.275,3.323,.821)
    for i in range(4):
        x=-5.10+i*3.40
        if warm:
            arch(x,4.57,1.559,2.84)
        else:
            slab(STEEL if not timber else WOOD,x-1.588,.0,4.309,.192,3.742,.214,.029)
            slab(STONE,x-1.588,0,4.309,.302,.448,.316,.031)
        door=i==1
        if door:
            slab(STEEL,x,.088,3.197,3.259,3.265,.11)
            slab(STEEL,x,.1,2.79,3.244,3.117,.771)
        else:
            window(x,i,style)
            for edge in (-1,0,1):
                slab(STEEL,x+1.466*edge,.448,3.260,.084,2.857,.092)
            slab(STEEL,x,2.62,3.23,3.21,.139,.137)
        for j in (-1,1):
            slab(GLASS if door else 14,x+j*.737,.181 if door else .554,3.27,1.403,2.452 if door else 2.074,.061)
            slab(LIT if (i+int(timber))%3 else GLASS,x+j*.737,2.74,3.263,1.403,.466,.056)
            if door:
                pipe(COPPER,(x+j*.129,.951,3.296),(x+j*.129,.977,3.372),
                     (x+j*.129,1.476,3.372),(x+j*.129,1.511,3.296),r=.023)
            if door:
                slab(COPPER,x+j*.737,.235,3.306,1.403,.163,.032)
                slab(STEEL,x+j*.737,1.029,3.312,1.403,.052,.053)
        if not door:
            slab(STONE,x,.089,2.956,3.23,.472,.917)
        slab(LIT,x,3.414,3.73,1.817,.072,.127)
    if not warm:
        slab(STEEL,6.629,0,4.309,.192,3.742,.214)
    profile(STEEL,[(3.47,3.123),(3.47,4.713),(3.558,4.85),(3.81,4.85),(3.86,3.123)],-6.83,6.83)
    slab(COPPER,0,3.55,4.863,13.66,.073,.054)
    slab(CANVAS,0,3.402,4.866,7.174,.553,.139,.045)
    for h in (3.387,3.937):
        slab(COPPER,0,h,4.907,7.217,.037,.112)


def elevation(style,floors):
    ground_floor(style)
    warm=style=="Arcade"
    timber=style=="Lodge"
    skinmat=STONE if warm else (WOOD if timber else BRICK)
    # Solid envelope under the window recesses, wrapped around four sides.
    top=3.8+floors*3.10
    slab(skinmat,0,3.8,-.18,13.48,top-3.8,8.776)
    for floor in range(floors):
        y=3.8+floor*3.10
        slab(skinmat,0,y,-.137,13.603,.573,8.914)
        for side in [-1,1]:
            zz=4.23 if side>0 else -4.589
            for j in range(5):
                x=(j-2)*2.65
                unit=(j*31+floor*13+side*17+floors*37)**2%97
                lit=unit%9 in (0,1,5,6)
                slab(STEEL,x,y+.589,zz,1.998,2.174,.114)
                for a in [-1,1]:
                    slab(LIT if lit else GLASS,x+a*.451,y+.675,zz+side*.064,.827,1.958,.029)
                slab(STEEL,x,y+2.08,zz+side*.088,1.956,.057,.089)
                slab(STONE,x,y+.51,zz+side*.061,2.201,.107,.363)
                for a in [-1,1]:
                    slab(skinmat,x+a*1.153,y+.566,zz+side*.048,.34,2.27,.27)
                # Individual roller shades and different positions of the blinds.
                if unit%4:
                    h=.146+.128*(unit%7)
                    slab(WOOD if timber else CANVAS,x,y+2.62-h,zz+side*.101,1.77,h,.051)
                    slab(STEEL,x,y+2.596-h,zz+side*.118,1.792,.047,.079)
                if unit%5==3:
                    for k in range(6):
                        slab(STEEL,x,y+.781+k*.112,zz+side*.125,1.785,.052,.069)
            for j in range(3):
                z=j*2.65-2.78
                slab(STEEL,6.756*side,y+.631,z,.102,2.059,1.797)
                slab(GLASS,6.819*side,y+.749,z,.033,1.797,1.564)
                slab(STEEL,6.859*side,y+.7,z,.095,1.958,.069)
                slab(STONE,6.84*side,y+.57,z,.331,.102,2.011)
        if timber or (warm and floor==0):
            slab(STONE,0,y,4.601,12.53,.16,1.155)
            for x in (-6.14,-3.071,0,3.071,6.14):
                pipe(STEEL,(x,y+.121,5.074),(x,y+1.28,5.074),r=.042)
            for h in (.504,.836,1.24):
                pipe(STEEL,(-6.15,y+h,5.074),(6.15,y+h,5.074),r=.035)
            for s in (-1,1):
                for h in (.504,.836,1.24):
                    pipe(STEEL,(s*6.14,y+h,4.20),(s*6.14,y+h,5.074),r=.034)
    slab(STONE,0,top-.12,-.18,13.973,.241,9.395)
    slab(ROOF,0,top+.121,-.18,13.83,.278,9.18)
    if timber:
        profile(ROOF,[(top+.319,-4.981),(top+2.121,0),(top+2.322,0),(top+.524,-4.981)],-7.,7.)
        profile(ROOF,[(top+2.121,0),(top+.321,4.754),(top+.521,4.754),(top+2.322,0)],-7.,7.)
        for s in [-1,1]:
            x=s*6.712
            m[WOOD].face([(x,top+.31,-4.7),(x,top+2.196,0),(x,top+.31,4.46)],(s,0,0))
    else:
        for x in (-4.46,3.287):
            slab(STEEL,x,top+.39,-.37,1.724,1.018,2.112,.07)
            for i in range(7):
                slab(ROOF,x,top+.526+.1*i,.738,1.519,.053,.146)
            turned(STEEL,x,1.964,[(top+.335,.173),(top+1.831,.164),(top+1.868,.283),(top+1.934,.281)])
    for s in [-1,1]:
        pipe(STEEL,(s*6.519,3.742,4.438),(s*6.519,top,4.438),r=.078)
        for j in range(floors+1):
            pipe(STEEL,(s*6.519,3.8+j*3.1,4.179),(s*6.519,3.8+j*3.1,4.442),r=.091)
    finish(style)

def millwork():
    # Ground floor shop cabinet. Work surface carries real coffee props.
    start()
    slab(STEEL,0,0,0,1.423,.146,1.237,.046)
    slab(WOOD,0,.14,0,1.545,.873,1.331,.087)
    for s in (-1,1):
        for j in range(-3,4):
            slab(STEEL,s*.771,.192,j*.162,.055,.747,.051)
        slab(COPPER,s*.785,.19,0,.026,.041,1.191)
    for j in (-1,1):
        slab(STEEL,j*.339,.181,.677,.601,.738,.032)
        slab(WOOD,j*.339,.214,.697,.542,.679,.028)
        pipe(COPPER,(j*.161,.671,.715),(j*.161,.818,.715),r=.021)
    slab(STONE,0,.999,0,1.649,.121,1.449,.116,.017)
    finish("Mill")
    # Three deep shelves with raised metal edges and indexed files.
    start()
    for s in (-1,1):
        for j in (-1,1):
            pipe(STEEL,(s*.572,0,j*.676),(s*.572,1.899,j*.676),r=.038)
    for k in range(4):
        y=.082+k*.566
        slab(WOOD,0,y,0,1.309,.068,1.475)
        if k==3:break
        for j in (-1,1):
            for i in range(-2,3):
                h=.361+.04*((i+k)%3)
                slab((WOOD,STEEL,CANVAS)[(j+k+i)%3],i*.217,y+.068,j*.358,.203,h,.508)
                slab(CERAMIC,i*.217,y+.204,j*.617,.133,.073,.011)
    finish("Files")
    start()
    for s in (-1,1):
        slab(STEEL,s*.666,.0,0,.088,.729,1.17)
        slab(STEEL,s*.666,.0,0,.173,.041,1.296,.031)
    slab(WOOD,0,.711,0,1.629,.097,1.372,.109,.016)
    slab(STEEL,.446,.072,0,.387,.65,1.048)
    for j in range(3):
        slab(WOOD,.446,.101+j*.196,.532,.341,.16,.044)
        pipe(STEEL,(.391,.203+j*.196,.577),(.535,.203+j*.196,.577),r=.012)
    turned(STEEL,-.113,-.314,[(.807,.19),(.829,.19),(.851,.044),(1.138,.044)])
    slab(STEEL,-.113,1.039,-.325,.813,.454,.073,.023)
    slab(GLASS,-.113,1.066,-.284,.75,.389,.013)
    slab(STEEL,-.113,.81,.128,.498,.029,.195,.021)
    for i in range(4):
        slab(CERAMIC,-.113,.838,.056+i*.04,.431,.002,.017)
    finish("Workdesk")
    # Repeating deep transom and glazed wainscot with a cable tray.
    start()
    slab(BRICK,0,0,-.063,4.172,5.058,.125)
    slab(STEEL,0,.14,.017,3.798,1.128,.083)
    for i in range(-4,5):
        slab(WOOD,i*.402,.204,.077,.368,1.026,.078)
    slab(COPPER,0,1.26,.087,4.14,.064,.137)
    slab(STEEL,0,1.46,.061,3.511,2.757,.133)
    for i in (-1,0,1):
        slab(GLASS,i*1.102,1.59,.134,1.039,1.947,.03)
        slab(LIT,i*1.102,3.617,.134,1.039,.471,.03)
        slab(STEEL,i*1.102,1.59,.161,.043,2.514,.03)
    for j in range(5):
        slab(STEEL,0,3.042+j*.096,.188,3.415,.042,.159)
    for s in (-1,1):
        slab(STONE,s*1.865,0,.049,.238,5.064,.221)
        slab(STONE,s*1.865,.004,.104,.317,.37,.309)
        pipe(COPPER,(s*1.654,.0,.18),(s*1.654,4.52,.18),r=.036)
    for y in (4.48,4.65):
        pipe(STEEL,(-2.086,y,.188),(2.086,y,.188),r=.067)
    finish("Transom")

def doorway():
    start()
    # Flush 2.72 by 2.95 m swing leaf hung at its right-hand datum.
    # Narrow perimeter framing, spring hinges, divided glazing and kick.
    for side in (-1,1):
        slab(STEEL,side*1.298,0,0,.124,2.95,.12,.009)
    for y,h in ((0,.247),(1.044,.092),(2.47,.066),(2.829,.121)):
        slab(STEEL,0,y,0,2.472,h,.114)
    for x in (-.412,.412):
        slab(STEEL,x,.247,0,.052,2.582,.084)
    for x in (-.834,0,.834):
        for y,h in ((.247,.797),(1.136,1.334),(2.536,.293)):
            slab(14,x,y,0,.804,h,.023)
    for side in (-1,1):
        slab(COPPER,0,.044,side*.059,2.409,.151,.012)
        for y in (.441,1.58,2.598):
            turned(COPPER,1.318,side*.033,[(y,.032),(y+.184,.032)])
        pipe(COPPER,(-1.167,.953,side*.039),(-1.167,1.012,side*.138),
             (-1.167,1.62,side*.138),(-1.167,1.69,side*.039),r=.027,n=12)
    finish("Entrance")

def public_space():
    # Octagonal glazed tree pit, cast lip and steel tree guard.
    start()
    turned(STONE,0,0,[(0,.573),(.092,.582),(.408,.702),(.486,.702),(.511,.662)],12)
    turned(STEEL,0,0,[(.425,.716),(.464,.716)],12)
    turned(DARK,0,0,[(.511,.589),(.521,.589)],12)
    for i in range(6):
        x,z=.353*cos(pi*i/3),.353*sin(pi*i/3)
        pipe(STEEL,(x,.49,z),(x,1.271,z),r=.019)
        for h in (.67,1.233):
            pipe(COPPER,(x,h,z),(.353*cos(pi*(i+1)/3),h,.353*sin(pi*(i+1)/3)),r=.022)
    finish("TreePit")
    # Open-sided stall with a braced ridge, valance, fitted sales tray
    # and produce. The player can walk up from either side.
    start()
    for s in (-1,1):
        for j in (-1,1):
            x,z=s*1.34,j*.633
            pipe(STEEL,(x,0,z),(x,2.562,z),r=.047)
            pipe(STEEL,(x,1.99,z),(x*.66,2.406,z),r=.034)
            turned(STEEL,x,z,[(.0,.123),(.141,.114),(.213,.049)])
        pipe(STEEL,(-1.59,2.395,s*.632),(1.59,2.395,s*.632),r=.055)
        pipe(STEEL,(s*1.34,2.406,-.77),(s*1.34,2.861,0),(s*1.34,2.406,.77),r=.048)
        pipe(STEEL,(s*1.157,.0,-.354),(s*1.157,.87,-.354),(s*1.157,.87,.354),(s*1.157,.0,.354),r=.062)
    pipe(STEEL,(-1.58,2.891,0),(1.58,2.891,0),r=.054)
    for i in range(-4,5):
        x=i*.38
        tint=CANVAS if i%2==0 else CERAMIC
        profile(tint,[(2.344,-.906),(2.911,0),(2.344,.906),(2.386,.906),(2.953,0),(2.386,-.906)],x-.19,x+.19)
        for s in (-1,1):
            slab(tint,x,2.148,.886*s,.38,.227,.047)
    slab(WOOD,0,.844,0,2.672,.118,1.028,.035)
    for i in (-1,0,1):
        x=.812*i
        slab(WOOD,x,.962,0,.779,.086,.833)
        for s in (-1,1):
            slab(WOOD,x,.963,s*.407,.799,.184,.049)
            slab(WOOD,x+.366*s,.969,0,.056,.187,.778)
        for j in range(4):
            for k in range(3):
                turned((BERRY,SAGE,COPPER)[i+1],x+(j-1.5)*.164,.21*(k-1),[(1.048,.037),(1.111,.081),(1.174,.062),(1.186,.031)],7)
    finish("Stall")

def generate():
    OUT.mkdir(parents=True,exist_ok=True)
    counter()
    lamp(5.07,1.94)
    counterwall()
    coffer()
    millwork()
    doorway()
    provisions()
    public_space()
    workshop()
    for style,count in (("Lodge",2),("Arcade",3),("Foundry",4)):
        elevation(style,count)
    totals=write_model(OUT,"street",parts,MATS,{},"NightGrid / Cascadia street and public rooms",binary=True)
    print(totals,sum(totals.values()))
    data=dict(source="tools/art/author_high_street.py",author="NightGrid Afterhours",units="metres",
              glb_sha256=hashlib.sha256((OUT/"street.glb").read_bytes()).hexdigest(),triangles=totals,
              surfaces="Existing Crane & Gear brick, roof and metal, Synaxis white plaster and walnut.")
    (OUT/"source.json").write_text(json.dumps(data,indent=2)+"\n",encoding="utf-8",newline="\n")

if __name__=="__main__":
    generate()
