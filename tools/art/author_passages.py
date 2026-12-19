"""Draw the four surveyed passages, game coordinates in metres. Blender 5.3."""
import hashlib
import json
import sys
from math import sin, cos, tau
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from author_shop_row import Part as Stock, OUT, bpy, parts, materials
from passage_bake import geometry, receiver, save_atlas

for name in ("Leaf", "Patina", "Paving", "Cool", "Metalwork", "Register", "Tile"):
    materials[name] = bpy.data.materials.new(name)


class Part(Stock):
    def __init__(self, name):
        super().__init__(name)
        self.tags = {}

    def label(self, x, sign, y, z, width, height, index):
        first = len(self.vertices)
        for u, v in ((0,0),(1,0),(1,1),(0,1)):
            self.tags[len(self.vertices)] = ((index%2+.018+u*.964)/2,(1-index//2+.035+v*.93)/2)
            self.vertices.append((x,-z+sign*width*(u-.5),y+height*(v-.5)))
        self.faces.append(tuple(range(first,first+4)))
        self.slots.append("Register")

    def finish(self):
        super().finish()
        mesh = bpy.data.objects[self.name].data
        for poly in mesh.polygons:
            if mesh.materials[poly.material_index].name=="Porcelain" and abs(poly.normal.z)<.98:
                poly.use_smooth = True
        for loop in mesh.loops:
            if loop.vertex_index in self.tags:
                mesh.uv_layers.active.data[loop.index].uv = self.tags[loop.vertex_index]

# Left and right wall faces, roof start and end along +Z, sheltered side.
sites = {
    "Rewind": (-2.40, 2.10, -6, -3, 1),
    "Supper": (-2.90, 3.25, -11, -4, -1),
    "Matinee": (-2.50, 2.25, -5, 0, 1),
    "Tide": (-3.05, 2.40, -12, -6, -1),
}


def pot(p, x, y, z, scale):
    def ring(h, r):
        return [(x+cos(i*tau/12)*r*scale, y+h*scale, z+sin(i*tau/12)*r*scale) for i in range(12)]
    p.loft("Shade", ring(0, .10), ring(.23, .148))
    p.loft("Patina", ring(.21, .154), ring(.25, .154))
    for i in range(17):
        angle = i*2.40
        h, r = .39+(i%5)*.082, .11+(i%4)*.08
        def leaf(t, w, drop=0):
            return (x+scale*(cos(angle)*t*r-sin(angle)*w),
                    y+scale*(.23+(h-.23)*t-drop), z+scale*(sin(angle)*t*r+cos(angle)*w))
        p.loft("Leaf", *[[leaf(0, 0, d), leaf(.68, .045, d), leaf(1, 0, .11+d),
                          leaf(.68, -.045, d)] for d in (0, .005)])


def bank(p, x, sign, z, y, count, balcony=False):
    s = p.stile
    width = count*.73
    # Deep return around divided sash and an individual rolled shade per light.
    for q in (0, 1.63):
        s("Cast", x+.09*sign, y+q, z, .24, .11, width+.24)
    for i in range(count+1):
        u = z-width/2+i*.73
        s("Sash", x+.066*sign, y+.11, u, .15, 1.52, .073)
        if i < count:
            s("Spandrel", x+.031*sign, y+.11, u+.365, .05, 1.52, .68)
    s("Sash", x+.084*sign, y+1.21, z, .13, .056, width)
    if not balcony:
        return
    s("Lintel", x+.52*sign, y-.16, z, 1.1, .16, width+.5, .035)
    for i in range(3):
        u = z+(i-1)*(width/2+.12)
        p.pipe("Sash", (x,y-.98,u),(x+.98*sign,y-.14,u),.055)
    edge = x+sign*1.02
    for h in (.12, 1.11):
        p.pipe("Sash", (edge,y+h,z-width/2-.2),(edge,y+h,z+width/2+.2),.035)
        for a in (-1, 1):
            u = z+a*(width/2+.2)
            p.pipe("Sash", (x,y+h,u),(edge,y+h,u),.035)
    for i in range(27):
        u = z+(i/26-.5)*(width+.4)
        p.pipe("Sash", (edge,y,u),(edge,y+1.11,u),.014,6)
    for a in (-1, 1):
        for i in range(1,8):
            u = z+a*(width/2+.2)
            p.pipe("Sash", (x+sign*i*.13,y,u),(x+sign*i*.13,y+1.11,u),.014,6)
        pot(p,x+.7*sign,y,z+a*width*.41,1.2 if a==1 else .87)


def plant(p, x, sign, z, high):
    # Refrigeration condenser, intake fins and bolted, triangulated wall seats.
    s = p.stile
    for offset in (-.45,.45):
        u = z+offset
        s("Sash",x+.26*sign,high-.07,u,.56,.07,.07)
        p.pipe("Sash",(x,high-.45,u),(x+sign*.47,high,u),.032)
    s("Lintel",x+sign*.27,high,z,.45,.78,1.24,.05)
    p.label(x+.499*sign,sign,high+.676,z+.37,.206,.072,2)
    a = x+.5*sign
    b = high+.39
    for i in range(13):
        s("Sash",a,high+.07+.05*i,z+.376,.021,.023,.29)
    p.pipe("Sash",(a,b,z-.19),(a+.014*sign,b,z-.19),.32,24)
    for i in range(8):
        angle = tau*i/8
        def blade(t, r, d):
            return (a+sign*d,b+r*cos(angle+t),z-.19+r*sin(angle+t))
        p.loft("Lintel", *[[blade(0,.04,d),blade(.42,.27,d),blade(.75,.24,d)] for d in (.018,.03)])
    for i in range(-5,6):
        v = (.32**2-(.054*i)**2)**.5
        p.pipe("Lintel",(a+.044*sign,b+i*.054,z-.19-v),(a+.044*sign,b+i*.054,z-.19+v),.007,5)
    for i in (0,.095):
        p.pipe("Patina",(x+.2*sign,high+.21+i,z+.61),(x+.2*sign,high+.21+i,z+1.08),.031)
        p.pipe("Patina",(x+.2*sign,high+.21+i,z+1.08),(x-.02*sign,high+.21+i,z+1.08),.031)


def services(p, x, sign, z, top):
    s = p.stile
    # Rain leader runs into a gully. Saddles are fastened to the walls.
    a = x+.129*sign
    p.pipe("Patina",(a,.17,z),(a,top,z),.087,12)
    p.pipe("Patina",(a,top,z),(x,top+.21,z),.087,12)
    for i in range(int(top/1.75)+1):
        h = .33+i*1.65
        p.pipe("Sash",(a,h,z),(a,h+.074,z),.101,12)
        s("Lintel",x+.052*sign,h,z,.12,.08,.25)
    for j in range(3):
        h = 3.68+j*.103
        p.pipe("Lintel",(x+.056*sign,h,-13.6),(x+.056*sign,h,4.36),.035)
        for u in (-13.6,4.36):
            p.pipe("Lintel",(x+.056*sign,h,u),(x-.01*sign,h,u),.035)
    for i in range(10):
        s("Sash",x+.051*sign,3.55,-13.5+i*1.95,.105,.42,.042)
    # Junction with ceramic isolators and remote meter.
    s("Lintel",x+sign*.103,1.14,z+.72,.24,.86,.68,.032)
    s("Sash",x+sign*.232,1.53,z+.72,.027,.28,.5)
    s("Cool",x+sign*.253,1.62,z+.65,.023,.082,.24)
    # Door gasket, folded lip, real fasteners and earthed IO block.
    for end in (-1,1):
        s("Sash",x+sign*.225,1.16,z+.72+end*.297,.01,.79,.009)
        for h in (1.19,1.94):
            u = z+.72+end*.264
            p.pipe("Sash",(x+sign*.222,h,u),(x+sign*.24,h,u),.021,12)
            p.pipe("Lintel",(x+sign*.24,h,u),(x+sign*.252,h,u),.014,6)
        for h in (1.29,1.75):
            p.pipe("Patina",(x+sign*.21,h,z+.72+end*.331),(x+sign*.21,h+.102,z+.72+end*.331),.019)
    s("Lintel",x+sign*.144,1.991,z+.72,.312,.034,.748,.01)
    p.label(x+sign*.227,sign,1.895,z+.72,.39,.111,0)
    p.label(x+sign*.25,sign,1.661,z+.891,.108,.095,1)
    for i in range(8):
        s("Sash",x+sign*.266,1.639,z+.56+.024*i,.005,.013+.005*(i%4),.015)
    for j in range(4):
        u = z+.49+j*.136
        p.pipe("Lintel",(x+.08*sign,2,u),(x+.08*sign,3.68,u),.022)
        s("Sash",x+sign*.23,1.22+j*.058,z+.72,.021,.029,.48)
        p.pipe("Sash",(x+.08*sign,2,u),(x+.08*sign,2.09,u),.04)


def span(p, l, r, z, y, truss):
    # Two clevis blocks carry a group of sagging messenger lines.
    for x in (l,r):
        p.stile("Lintel",x,y-.18,z,.26,.44,.51)
    for j in range(3):
        def point(i):
            t = i/12
            return (l+t*(r-l),y+.087*j-(.57+.21*j)*4*t*(1-t),z+(j-1)*.14)
        for i in range(12):
            p.pipe("Sash",point(i),point(i+1),.024 if j==0 else .014,6)
    if truss:
        for h in (y+.39,y+1.24):
            p.stile("Patina",(l+r)/2,h,z,r-l+.04,.11,.42)
        for j in range(8):
            p.pipe("Lintel",(l+j*(r-l)/8,y+.45+.85*(j%2),z),
                   (l+(j+1)*(r-l)/8,y+1.30-.85*(j%2),z),.051)
        for u in (-.135,.135):
            p.pipe("Sash",(l,y+1.47,z+u),(r,y+1.47,z+u),.124,12)


def shelter(p, x, sign, start, end, name):
    s = p.stile
    mid = (start+end)/2
    reach = {"Rewind":1.5,"Supper":2.75,"Matinee":1.8,"Tide":2.62}[name]
    edge = x+sign*reach
    key = {"Rewind":"Patina","Supper":"Vermilion","Matinee":"Sash","Tide":"Display"}[name]
    count = int(end-start)
    for i in range(count+1):
        u = start+i
        p.pipe("Sash",(x,3.45,u),(edge,2.85,u),.045)
        p.pipe("Lintel",(x,2.5,u),(x+sign*reach*.72,3.015,u),.033)
        s("Sash",x,2.39,u,.13,1.18,.10)
        if i == count:
            continue
        p.loft(key,*[[(x,3.48+d,v),(edge,2.88+d,v),(edge,2.88+d,v+.99),(x,3.48+d,v+.99)]
                     for d in (0,.028) for v in [u]])
        if name == "Supper":
            s(key,edge,2.64,u+.5,.032,.24,.974)
            s("Shade",edge+sign*.018,2.665,u+.5,.014,.026,.974)
    p.pipe("Lintel",(edge,2.86,start),(edge,2.86,end),.05)
    # Surface conduit ends at the wall. Each pendant stem terminates in a boot.
    if name in ("Supper","Matinee"):
        a = edge-sign*.27
        p.pipe("Sash",(a,2.91,start),(a,2.91,end),.026)
        p.pipe("Sash",(a,2.91,start),(x,3.39,start),.026)
        for i in range(count):
            u = start+i+.5
            p.pipe("Lintel",(a,2.844,u),(a,2.938,u),.047)
    else:
        p.pipe("Sash",(x,3.33,mid),(x+sign*.89,3.18,mid),.026)
        for off in (-.71,.71):
            p.pipe("Lintel",(x+.89*sign,3.19,mid+off),(x+.89*sign,3.38,mid+off),.038)
    if name in ("Supper","Matinee"):
        # Ribbed amber pendants and their overhead supply.
        for i in range(count):
            u = start+i+.5
            a = edge-sign*.27
            y = 2.49+.07*(i%2)
            p.pipe("Sash",(a,y,u),(a,2.98,u),.014)
            for h,k,r,q in [(-.19,"Sash",.09,.09),(-.15,"Lens",.09,.145),(-.09,"Lens",.145,.145),
                             (.10,"Lens",.145,.09),(.15,"Sash",.09,.09)]:
                h2 = {-.19:-.15,-.15:-.09,-.09:.10,.10:.15,.15:.19}[h]
                def ring(t, radius):
                    return [(a+radius*cos(j*tau/12),y+t,u+radius*sin(j*tau/12)) for j in range(12)]
                p.loft(k,ring(h,r),ring(h2,q))
            for level in (-.098,.105):
                p.loft("Shade",ring(level,.146),ring(level+.011,.146))
    else:
        s("Sash",x+sign*.89,3.07,mid,.23,.16,1.82)
        s("Lens",x+sign*.89,3.03,mid,.182,.052,1.74)
    if name == "Tide":
        for h in range(6):
            s("Walnut",x+sign*(.12+h*.083),.56,mid,.074,.061,4.2,.014)
        for h in range(4):
            s("Walnut",x+sign*.09,.74+h*.11,mid,.07,.097,4.2)
        for i in (-1.8,0,1.8):
            s("Sash",x+sign*.308,.49,mid+i,.61,.07,.096)
            p.pipe("Sash",(x,.19,mid+i),(x+sign*.51,.5,mid+i),.046)
        for i in (-2.49,2.49):
            pot(p,x+sign*.39,.15,mid+i,1.84)
        return
    if name == "Matinee":
        # Two rows of secure parcel doors under a check-in screen.
        s("Patina",x+sign*.228,.15,mid,.49,1.98,3.79,.04)
        for i in range(8):
            u = mid+(i-3.5)*.46
            for j in range(3):
                h = .27+.59*j
                s("Sash",x+sign*.472,h,u,.04,.56,.432,.01)
                s("Lintel",x+sign*.5,h+.26,u+.143,.02,.116,.054)
                s("Cool",x+sign*.513,h+.415,u+.143,.006,.016,.046)
                if j==0 and i%2==0:
                    p.label(x+sign*.496,sign,h+.44,u-.036,.211,.077,3)
        s("Cool",x+sign*.51,1.5,mid,.04,.29,.65)
        for j in range(3):
            s("Sash",x+sign*.533,1.55+j*.06,mid-.095,.011,.026,.30-j*.048)
        for j in range(6):
            s("Sash",x+sign*.533,1.56,mid+.085+j*.032,.011,.13,.011+j%2*.012)
        return
    # Shallow closed service vitrine against a solid wall. No imitation entrance.
    w = 2.65 if name=="Rewind" else 4.86
    s("Walnut",x+sign*.25,.15,mid,.53,.87,w,.025)
    for i in range(int(w/.12)):
        s("Sash",x+sign*.524,.23,mid-w/2+.08+i*.12,.018,.76,.014)
    s("Lintel",x+sign*.352,1.02,mid,.73,.068,w+.15,.028)
    s("Tile" if name=="Supper" else "Sash",x+sign*.054,1.09,mid,.14,1.38,w)
    for i in (-1,1):
        s("Walnut",x+sign*.25,1.09,mid+i*w/2,.52,1.35,.093)
    s("Walnut",x+sign*.25,2.42,mid,.52,.13,w+.12)
    s("Lens",x+sign*.34,2.382,mid,.12,.051,w-.18)
    s("Display",x+sign*.498,1.09,mid,.012,1.293,w)
    for h in (1.09,1.73):
        s("Walnut",x+sign*.28,h,mid,.41,.043,w)
        for i in range(8 if name=="Supper" else 5):
            u = mid-w/2+.32+i*(w-.64)/(7 if name=="Supper" else 4)
            if name=="Supper":
                for j in range(1+i%3):
                    y = h+.043+.049*j
                    def ring(t, r):
                        return [(x+sign*.30+r*cos(n*tau/20),t,u+r*sin(n*tau/20)) for n in range(20)]
                    # Glazed foot, rounded shoulder and rolled rim. Continuous
                    # rings avoid internal caps where the sections meet.
                    first = len(p.vertices)
                    profile = [(0,.063),(.014,.064),(.035,.111),(.067,.14),(.094,.153),(.101,.149)]
                    for dy,radius in profile:
                        p.vertices.extend((a,-c,b) for a,b,c in ring(y+dy,radius))
                    for k in range(len(profile)-1):
                        for n in range(20):
                            a = first+20*k+n
                            b = first+20*k+(n+1)%20
                            p.faces.append((a,a+20,b+20,b))
                            p.slots.append("Porcelain")
                    p.loft("Shade",ring(y+.094,.149),ring(y+.101,.149))
                for t in (-.039,.039):
                    p.pipe("Walnut",(x+sign*.26,y+.11,u-.14+t),(x+sign*.33,y+.11,u+.21+t),.008)
                if i%2==0:
                    for t in (-.067,.067):
                        p.pipe("Porcelain",(x+sign*.31,y+.098,u+t),(x+sign*.31,y+.113,u+t),.048,10)
                        p.pipe("Shade",(x+sign*.31,y+.113,u+t),(x+sign*.31,y+.117,u+t),.028,10)
                else:
                    for j in range(5):
                        p.pipe("Leaf",(x+sign*(.24+j*.024),y+.099,u-.04),(x+sign*(.24+j*.024),y+.123,u-.02),.019,6)
                # Set a filled tea flask alongside alternate bowls on the long shelf.
                if i<7 and i%2==0:
                    for low,high,r,key in [(0,.23,.062,"Vermilion"),(.23,.32,.035,"Porcelain"),(.32,.355,.04,"Sash")]:
                        p.pipe(key,(x+sign*.31,h+.043+low,u+.302),(x+sign*.31,h+.043+high,u+.302),r,12)
            else:
                # Cable spools on the winding shop's display shelf.
                for a,b,r,key in [(.18,.205,.158,"Lintel"),(.205,.394,.13,"Shade"),(.394,.42,.158,"Lintel"),(.42,.43,.058,"Sash")]:
                    p.pipe(key,(x+sign*a,h+.201,u),(x+sign*b,h+.201,u),r,14)
                for j in range(6):
                    p.pipe("Shade",(x+sign*.422,h+.201+.107*cos(tau*j/6),u+.107*sin(tau*j/6)),
                           (x+sign*.43,h+.201+.107*cos(tau*j/6),u+.107*sin(tau*j/6)),.022,6)
    for i in (-1,1):
        pot(p,x+sign*.61,1.09,mid+i*(w/2-.12),.71)


def paving(p, l, r):
    s = p.stile
    # Shallow cast falls and slotted drain at the existing service strip.
    for x in (l,r):
        sign = 1 if x<0 else -1
        a = x+sign*.35
        s("Sash",a,.124,-4,.18,.029,19.8)
        for i in range(99):
            s("Lintel",a,.153,-13.8+i*.2,.18,.014,.062)
        s("Cast",x+sign*.13,.102,-4,.26,.069,19.8)
    for i in range(11):
        s("Paving",(l+r)/2,.096,-13+i*1.8,r-l-.88,.063,1.791,.01)


def reclaim():
    p = Part("Reclaim")
    s = p.stile
    for x in (-.88,.88):
        for z in (-.67,.67):
            p.pipe("Sash",(x-.064,.118,z),(x+.064,.118,z),.118,14)
            s("Lintel",x,.11,z,.063,.18,.082)
    s("Patina",0,.22,0,2.31,1.06,1.77,.122)
    for y in (.26,1.18):
        s("Lintel",0,y,0,2.35,.098,1.8,.069)
    for d in (-1,1):
        for i in range(6):
            s("Patina",-.975+i*.39,.31,d*.885,.062,.87,.047,.016)
        s("Sash",.618*d,1.28,0,1.23,.124,1.88,.061)
        for i in range(5):
            s("Sash",d*(.14+i*.235),1.40,0,.065,.04,1.68,.019)
        for a in (-1,1):
            s("Shade",.614*d,1.19,a*.907,.29,.078,.018)
            p.pipe("Lintel",(.43*d,1.343,a*.941),(.83*d,1.343,a*.941),.029)
            s("Lintel",d*1.154,.71,a*.58,.069,.285,.18,.022)
    p.finish()


# Original enamel wayfinding. Centreline strokes on a 2 x 3 grid.
letters = {
    "C":["2068"],"O":["20682"],"U":["0682"],"L":["068"],"T":["02","17"],
    "B":["06853","01253"],"A":["63158","35"],
    "I":["02","17","68"],"R":["60253","48"],"S":["203586"],"N":["6082"],
    "W":["06482"],"F":["602","34"],"E":["602","35","68"],"D":["6015876"],
    "P":["60253"],"K":["06","238"],"H":["06","35","28"],"Y":["042","47"]
}


def blade(p,x,sign,z,word,key):
    # Suspended on a projecting steel return with two drop bolts.
    a = x+sign*.78
    s = p.stile
    s("Sash",a,3.23,z,1.58,.08,.09)
    s("Sash",x,2.41,z,.15,1.11,.15)
    p.pipe("Sash",(x,3.53,z),(x+sign*.86,3.26,z),.041)
    for t in (-.51,.51):
        p.pipe("Lintel",(a+t,3.02,z),(a+t,3.25,z),.026)
    s("Sash",a,2.42,z,1.39,.67,.153,.04)
    s(key,a,2.46,z,1.31,.59,.17,.032)
    for face in (-1,1):
        for i,ch in enumerate(word):
            def point(j):
                return (a+face*((i-(len(word)-1)/2)*.205+(j%3-1)*.059),
                        2.784+(.5-j//3/3)*.254,z+face*.089)
            for line in letters[ch]:
                for u,v in zip(line,line[1:]):
                    p.pipe("Lens",point(int(u)),point(int(v)),.013,6)
        for j in range(3):
            s("Lens",a+face*(j-1)*.24,2.554,z+.09*face,.19,.022,.012)


def screen(p,x,sign,z,w,h):
    # Corrugated service shutter on guides, closed to preserve the original wall.
    s = p.stile
    s("Lintel",x+.056*sign,.16,z,.115,h,w)
    for j in range(int(h/.087)):
        s("Sash",x+.118*sign,.16+j*.087,z,.031,.029,w)
    for d in (-1,1):
        s("Patina",x+.087*sign,.16,z+d*w/2,.211,h,.095,.026)
    s("Patina",x+.154*sign,h+.12,z,.33,.24,w+.16,.04)
    for i in (-1,1):
        s("Shade",x+.144*sign,.42,z+i*.41,.034,.06,.36)


def build(name, l, r, start, end, sign):
    p = Part(name)
    x, opposite = (l,r) if sign==1 else (r,l)
    paving(p,l,r)
    shelter(p,x,sign,start,end,name)
    word, color = {"Rewind":("COIL","Patina"),"Supper":("BROTH","Vermilion"),
                   "Matinee":("PICKUP","Sash"),"Tide":("TIDE","Patina")}[name]
    blade(p,x,sign,start-.38,word,color)
    services(p,opposite,-sign,-11.65,11.7)
    services(p,x,sign,2.27,10.3)
    plant(p,opposite,-sign,-8.28,2.78)
    plant(p,x,sign,.82,4.38)
    span(p,l,r,-10 if name in ("Rewind","Matinee") else -2,6.65,name in ("Rewind","Tide"))
    span(p,l,r,3.85,7.25,False)
    for j in range(3):
        z = -11.46+j*5.04
        bank(p,x,sign,z,5.18 if j!=2 else 6,3 if name=="Rewind" else 4,j==1 and name!="Tide")
        bank(p,opposite,-sign,z+1.72,4.45,5 if name=="Supper" else 3,j==2)
        if name!="Rewind":
            bank(p,opposite,-sign,z+1.72,8.3,4,j==0 and name=="Matinee")
    # An occupied lower workshop faces the canopy.
    if name=="Rewind":
        screen(p,opposite,-sign,-5.2,3.65,2.65)
        bank(p,opposite,-sign,-.41,.97,5)
    elif name=="Tide":
        screen(p,opposite,-sign,-1,3.2,2.66)
        bank(p,opposite,-sign,-5.7,1.28,3)
    elif name=="Matinee":
        bank(p,opposite,-sign,-4.95,.68,5)
        screen(p,opposite,-sign,.25,2.1,2.26)
    else:
        bank(p,opposite,-sign,-5.23,.84,4)
        bank(p,opposite,-sign,-1.55,.84,4)
    bank(p,opposite,-sign,3.69,1.15,3)
    if name in ("Supper","Tide"):
        screen(p,x,sign,-.86,3.02,2.54)
    if name in ("Rewind","Supper"):
        for u in (2.9,5.42):
            p.stile("Sash",(l+r)/2,3.25,u,r-l+.04,.19,.125)
            for wall,d in ((l,1),(r,-1)):
                p.pipe("Sash",(wall,2.44,u),(wall+d*.85,3.3,u),.048)
        for i in range(16):
            a = l+(r-l)*(i+.5)/16
            p.stile("Walnut",a,3.44,4.15,.135,.135,2.87,.018)
    if name=="Matinee":
        bank(p,x,sign,-9.68,1.06,5)
    if name=="Rewind":
        bank(p,x,sign,-10.35,.93,5)
    p.finish()


reclaim()
atlas = []
for name, args in sites.items():
    build(name,*args)
    tree = geometry(bpy.data.objects[name].data, materials["Metalwork"])
    atlas.append(receiver(name,args,tree))
    print("BAKED",name,flush=True)
save_atlas(OUT/"passage_field.png",atlas)
target = OUT/"passages.glb"
bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB", export_yup=True,
                          export_animations=False, export_tangents=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=True)
(OUT/"passages.json").write_text(json.dumps({
    "author":"NightGrid Afterhours", "blender":bpy.app.version_string,"units":"metres",
    "source":"tools/art/author_passages.py","profiles":"tools/art/author_shop_row.py",
    "triangles":parts,"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),
    "bake":"tools/art/passage_bake.py", "field_sha256":hashlib.sha256((OUT/"passage_field.png").read_bytes()).hexdigest(),
    "walls_roof_side":sites, "runtime":"scripts/shop_row.gd"
},indent=2)+"\n",encoding="utf-8")
print("PASSAGES",parts)
