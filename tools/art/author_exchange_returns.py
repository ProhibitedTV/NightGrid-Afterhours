"""Blender 5.3. Positive Z faces the sidewalk. Service doors are closed."""
import hashlib
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from author_shop_row import Part, OUT, bpy, parts


def sash(p, x, y, w, h, bays, industrial):
    # Cast outer jambs stand forward of the glazed pocket. The existing
    # solid wall behind it separates this proxy from the playable lobby.
    s = p.stile
    a, b = x-w/2, x+w/2
    stock = "Cast" if industrial else "Lintel"
    p.rail(stock, a-.18, b+.18, [(y-.18, -.01), (y-.18, .315),
                               (y-.055, .315), (y, .06), (y, -.01)])
    s(stock, x, y+h, .119, w+.34, .185, .273, .017)
    for edge in a-.078, b+.078:
        s(stock, edge, y, .107, .156, h, .239, .012)
    for j in range(bays):
        xx = a+w*(j+.5)/bays
        s("Spandrel", xx, y, .033, w/bays-.014, h, .046)
    for j in range(bays+1):
        s("Sash", a+w*j/bays, y, .096, .062, h, .122)
    for yy in (y, y+h*.66, y+h-.052):
        s("Sash", x, yy, .097, w, .052, .116)
    if not industrial:
        for j in range(3):
            p.rail("Lintel", a-.10, b+.10, [(y+h+.05, .22+j*.13),
                   (y+h+.086, .22+j*.13), (y+h+.14, .31+j*.13), (y+h+.103, .31+j*.13)])
        for edge in a+.11, b-.11:
            s("Sash", edge, y+h+.007, .39, .06, .076, .52)


def wall(name, industrial, side=False, floor=False):
    p = Part(name)
    s = p.stile
    width = 24 if side else 16
    half = width/2
    height = 3.45 if floor else (8.2 if side else 4.55)
    stone = "Cast" if industrial else "Lintel"
    # Horizontal coping, staggered engaged piers, buttress feet.
    p.rail(stone, -half, half, [(height-.24, -.02), (height-.24, .17),
           (height-.15, .27), (height-.055, .27), (height, -.018)])
    for edge in [-half+.26, half-.26]:
        s(stone, edge, 0, .101, .46 if industrial else .31, height-.14, .23, .03)
        if not floor:
            s("Cast", edge, 0, .143, .59, .82, .32, .035)
    if floor:
        for x in ([-5.1, 0, 5.1] if industrial else [-4.83, 3.88]):
            sash(p, x, .74 if industrial else .39, 3.43 if industrial else 5.42,
                 2.02 if industrial else 2.43, 4, industrial)
        if not industrial:
            for x in [-1.69, -1.23, -.77, -.31, .15, .61]:
                s("Sash", x, 0, .201, .09, height, .43, .021)
        p.finish()
        return
    # A rolling goods shutter on the workshop, louvred air intake on the office.
    door = (-3.9 if industrial else 3.84)
    direction = -1 if industrial else 1
    s("Sash", door, .017, .037, 3.43, 3.07, .091)
    for j in range(26 if industrial else 15):
        y = .081+j*(.112 if industrial else .191)
        p.rail("Lintel", door-1.61, door+1.61, [(y, .09), (y+.033,.123),
               (y+(.10 if industrial else .146), .098), (y+.084, .078)])
    for x in door-1.75, door+1.75:
        s(stone,x,0,.105,.20,3.28,.267,.014)
    s(stone,door,3.07,.164,3.8,.31,.356,.034)
    # Locked staff entry with vision panel, panic hardware, reader and hood.
    x = direction*.49
    s("Sash",x,.011,.043,1.28,2.48,.113,.016)
    s("Lintel",x,.045,.106,1.101,2.324,.059,.009)
    s("Spandrel",x,1.36,.145,.76,.75,.037)
    for yy in (1.345,2.105):
        s("Sash",x,yy,.167,.85,.04,.044)
    s("Cast",x,0,.142,1.37,.054,.32,.01)
    s("Sash",x+.73,1.13,.097,.126,.211,.19,.019)
    p.pipe("Lintel",(x+.397,.93,.19),(x+.397,1.24,.19),.024)
    for yy in (.93,1.24):
        p.pipe("Lintel",(x+.397,yy,.124),(x+.397,yy,.19),.022)
    p.rail("Sash",x-1.04,x+1.04,[(2.62,-.01),(2.58,.96),(2.698,.96),(2.81,-.01)])
    s("Lens",x,2.588,.56,.82,.036,.16)
    for edge in x-.85,x+.85:
        p.pipe("Sash",(edge,2.68,.84),(edge,3.14,.03),.022)
    sash(p,-direction*4.21,.86,4.69,2.14,5,industrial)
    # Twin utility runs, solid pipe shoes and a shouldered copper offset.
    for i in range(2):
        a = direction*(6.37+i*.23)
        for v,u in [((a,0,.16),(a,.63,.16)),((a,.63,.16),(a+.119,.86,.16)),
                    ((a+.119,.86,.16),(a+.119,height,.16))]:
            p.pipe("Sash",v,u,.063 if i==0 else .038)
        for yy in (.27,1.35,2.9):
            s("Lintel",a+(.119 if yy>1 else 0),yy,.108,.166,.083,.246,.015)
    if side:
        for edge in (-9.42,9.42):
            sash(p,edge,1.08,2.603,1.96,3,industrial)
        for xx in (-9.28,-4.67,0.,4.67,9.28):
            sash(p,xx,4.98,3.62,2.29,4,industrial)
        s(stone,0,3.84,.102,width,.24,.254,.017)
    p.finish()


def hydrant():
    p = Part("Hydrant")
    def ring(a,b,r,mat="Vermilion",n=16):
        p.pipe(mat,(0,a,0),(0,b,0),r,n)
    ring(0,.116,.204,"Sash")
    ring(.095,.735,.151)
    for y in (.142,.71):
        ring(y,y+.059,.189)
    for i,r in enumerate([.164,.152,.131,.102,.081]):
        ring(.769+.033*i,.802+.033*i,r)
    ring(.93,.977,.055,"Lintel",5)
    for hand in [-1,1]:
        for a,b,r,mat in [(.092,.277,.075,"Vermilion"),(.26,.307,.097,"Lintel"),(.3,.347,.037,"Sash")]:
            p.pipe(mat,(hand*a,.57,0),(hand*b,.57,0),r,10)
    for a,b,r,mat in [(.086,.231,.11,"Vermilion"),(.22,.274,.128,"Lintel"),(.27,.32,.043,"Sash")]:
        p.pipe(mat,(0,.493,a),(0,.493,b),r,12)
    for x in (-.117,.117):
        for z in (-.117,.117):
            p.pipe("Lintel",(x,.715,z),(x,.794,z),.021,6)
    p.finish()


def luminaire():
    p=Part("Outreach")
    for y0,y1,r in [(0,.16,.231),(.148,.633,.158),(.62,3.8,.096),(3.78,6.95,.07)]:
        p.pipe("Sash",(0,y0,0),(0,y1,0),r,10)
    p.stile("Lintel",0,.82,.083,.134,.366,.06,.017)
    points=[(0,6.49,0),(-.12,6.73,0),(-.38,6.85,0),(-1.58,6.85,0)]
    for a,b in zip(points,points[1:]):
        p.pipe("Sash",a,b,.074)
    p.pipe("Sash",(0,6.11,0),(-.72,6.85,0),.027)
    p.stile("Sash",-1.58,6.636,0,.831,.195,.403,.102)
    p.stile("Lens",-1.58,6.599,0,.681,.039,.305,.055)
    for i in range(8):
        p.stile("Sash",-1.89+i*.083,6.82,0,.025,.052,.255)
    p.finish()


for industrial in (True, False):
    prefix = "Works" if industrial else "Office"
    wall(prefix+"Dock", industrial)
    wall(prefix+"Rear", industrial, floor=True)
    wall(prefix+"Street", industrial, side=True)
hydrant()
luminaire()
target=OUT/"returns.glb"
bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB", export_yup=True,
                          export_animations=False, export_tangents=True)
(OUT/"returns.json").write_text(json.dumps({
    "author":"NightGrid Afterhours", "blender":bpy.app.version_string,"units":"metres",
    "source":"tools/art/author_exchange_returns.py","profiles":"tools/art/author_shop_row.py",
    "triangles":parts,"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),
    "runtime":"scripts/shop_row.gd", "materials":"Shared shop row scan slots and city clock"
},indent=2)+"\n",encoding="utf-8")
print("RETURNS", parts)
