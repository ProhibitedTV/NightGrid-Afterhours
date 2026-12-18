"""Author the original Kestrel S6 service body in metres, +Y up and -Z forward."""

from hashlib import sha256
from math import cos, pi, sin, sqrt
import json
from pathlib import Path

from author_cinder_r9 import (Mesh, PAINT, DARK, GLASS, SEAT, ALLOY, HEAD, TAIL, REVERSE,
                             TITANIUM, SEAM, GRILLE, REFLECTOR, MATERIALS,
                             ease, interpolate, quad, skin, surfaces_from, tube, write_model)


OUT = Path(__file__).resolve().parents[2] / 'assets/models/nightgrid/kestrel_s6_utility'
AXLES = (-1.40, 1.43)
TYRE_RADIUS = .365
TRACK = .892
DOOR = (-.920,.584)
STATIONS = ((-2.35,.815,.783),(-2.20,.960,.868),(-1.74,1.024,.932),(-1.36,1.051,.983),
            (-.87,1.052,1.015),(.09,1.010,1.018),(.94,1.047,1.014),(1.80,1.066,1.001),
            (2.19,1.032,.979),(2.35,.947,.933))
FLOOR = .203
SOCKETS = {'SeatDriver':(-.52,.595,-.43),'SeatPassenger':(.52,.595,-.43),
           'CameraDriver':(-.52,1.397,-.64),'AudioMotor':(0.,.49,-1.68),
           'HeadlampL':(-.578,.661,-2.389),'HeadlampR':(.578,.661,-2.389),
           'TaillampL':(-.788,.692,2.351),'TaillampR':(.788,.692,2.351),
           'DoorHingeL':(-.982,.789,DOOR[0]),'DoorHingeR':(.982,.789,DOOR[0]),
           'CargoMount':(0.,.862,1.965),'RoofRackMount':(0.,1.602,1.01)}
for name,side,z in (('WheelFL',-1,AXLES[0]),('WheelFR',1,AXLES[0]),('WheelRL',-1,AXLES[1]),('WheelRR',1,AXLES[1])):
    SOCKETS[name] = (TRACK*side,TYRE_RADIUS,z)


def channels():
    return [Mesh() for _ in MATERIALS]


def arch(z):
    d = min(abs(z-a) for a in AXLES)
    return FLOOR + (.779-FLOOR)*sqrt(max(0.,1.-(d/.435)**2))**.73


def section(z, side):
    width,belt = interpolate(STATIONS,z)
    low = min(belt-.081,arch(z))
    return [(side*(width-inset),low+(belt-low)*height,z) for inset,height in
            ((.10,0.),(.055,.132),(.028,.30),(.038,.66),(.007,.86),(.025,.963),(.060,1.))]


def bonnet(z,u):
    width,belt = interpolate(STATIONS,z)
    return ((width-.060)*u,belt+.053*(1.-abs(u)**3),z)


def upper(z, u):
    # The service roof stays high over the rear seat and load deck.
    return ((.867-.046*ease(1.67,2.145,z))*u,
            1.635-.066*abs(u)**4-.035*ease(1.70,2.145,z)-.028*(1.-ease(-.706,-.43,z)),z)


def rectangular_panel(mesh, x0, x1, y0, y1, z, facing, radius):
    border = ((x0+radius,y0),(x1-radius,y0),(x1,y0+radius),(x1,y1-radius),
              (x1-radius,y1),(x0+radius,y1),(x0,y1-radius),(x0,y0+radius))
    mesh.face([(x,y,z) for x,y in border],(0,0,facing))


def body_mesh():
    body = channels()
    cuts = [min(STATIONS[0][0]+i*.075,2.35) for i in range(64)]
    cuts += [-2.35,2.35,-1.17,*DOOR]
    for a in AXLES:
        cuts += [a+.435*cos(i*pi/22) for i in range(23)]
    steps = sorted(set(cuts))
    across = (-1.,-.91,-.76,-.48,-.21,0.,.21,.48,.76,.91,1.)
    for a,b in zip(steps,steps[1:]):
        midpoint = (a+b)*.5
        for side in (-1,1):
            p,q = section(a,side),section(b,side)
            skin(body[GRILLE],p[:2],q[:2],(side,0,0))
            if not DOOR[0] < midpoint < DOOR[1]:
                skin(body[PAINT],p[1:],q[1:],(side,0,0))
            inner = [(x-side*.149,y-.004,z) for x,y,z in p[:1]+q[:1]]
            quad(body[DARK],p[0],q[0],inner[1],inner[0],(0,-1,0))
        if midpoint < -1.17 or midpoint > 2.145:
            skin(body[PAINT],[bonnet(a,u) for u in across],[bonnet(b,u) for u in across],(0,1,0))
    for z,facing in ((-2.35,-1),(2.35,1)):
        front = facing < 0
        # Terminate every flank rail at its exact station. Carry the bonnet
        # crown progressively into the stamped nose and tail panel.
        boundary = section(z,1)
        height = boundary[-1][1]-FLOOR
        def end_row(u):
            crown = bonnet(z,u)[1] - boundary[-1][1]
            row = []
            for width,y,_ in boundary:
                t = (y-FLOOR)/height
                row.append((u*width,y+crown*t,z-facing*.039*(1.-t)*(1.-abs(u)**3)))
            return row
        for a,b in zip(across,across[1:]):
            left,right = end_row(a),end_row(b)
            skin(body[GRILLE],left[:2],right[:2],(0,0,facing))
            skin(body[PAINT],left[1:],right[1:],(0,0,facing))
        if front:
            for x in (-.623,.623):
                rectangular_panel(body[DARK],x-.076,x+.076,.358,.497,-2.352,-1,.021)
            rectangular_panel(body[TITANIUM],-.676,.676,.318,.351,-2.356,-1,.012)
            rectangular_panel(body[GRILLE],-.426,.426,.548,.742,-2.355,-1,.035)
            for i in range(5):
                y = .564+.036*i
                def slat(x):
                    return [(x,y+t,-2.35-d) for t,d in
                            ((-.012,.005),(.001,.034),(.007,.036),(.013,.006))]
                skin(body[DARK],slat(-.413),slat(.413),(0,.24,-1))
            # Bridge the badge spine onto the leading edge of the vanes.
            for side in (-1,1):
                tube(body[TITANIUM],(0,.612,-2.391),(side*.064,.692,-2.391),.009,8)
                tube(body[GRILLE],(side*.216,.556,-2.36),(side*.216,.733,-2.36),.008,8)
        else:
            rectangular_panel(body[GRILLE],-.282,.282,.405,.598,2.36,1,.035)
            rectangular_panel(body[TITANIUM],-.233,.233,.445,.555,2.365,1,.024)
    roof_stations = (-.706,-.49,-.20,.23,.72,1.22,1.66,1.96,2.145)
    for a,b in zip(roof_stations,roof_stations[1:]):
        skin(body[PAINT],[upper(a,u) for u in across],[upper(b,u) for u in across],(0,1,0))
    for at,roof,facing in ((-1.17,-.706,-1),(2.35,2.145,1)):
        def glass(u,t):
            lower = bonnet(at,u)
            high = upper(roof,u)
            return tuple(a+(b-a)*t for a,b in zip(lower,high))
        for a,b in zip(across,across[1:]):
            for low,high in ((0.,.16),(.16,.89),(.89,1.)):
                frame = max(abs(a),abs(b)) == 1. or low == 0. or high == 1.
                m = PAINT if frame else GLASS
                quad(body[m],glass(a,low),glass(b,low),glass(b,high),glass(a,high),(0,.44,facing))
    for side in (-1,1):
        for a,b,mat in ((-1.17,-.920,PAINT),(.584,.684,PAINT),(.684,1.253,GLASS),
                        (1.253,1.335,PAINT),(1.335,1.982,GLASS),(1.982,2.35,PAINT)):
            p,q = section(a,side)[-1],section(b,side)[-1]
            u,v = (upper(max(-.706,min(z,2.145)),side) for z in (a,b))
            quad(body[mat],p,q,v,u,(side,0,0))
        for a in AXLES:
            ring = [section(a+.435*cos(i*pi/22),side)[0] for i in range(23)]
            inner = [(x-side*.194,y-.012,z) for x,y,z in ring]
            skin(body[DARK],ring,inner,(0,-1,0))
            for p,q in zip(inner,inner[1:]):
                quad(body[DARK],p,q,(q[0],.166,q[2]),(p[0],.166,p[2]),(side,0,0))
    # Raised floor closes the occupied cabin and cargo bay. Tubular roof rails
    # terminate on fixed mounts above the service roof.
    quad(body[DARK],(-.912,.323,-1.18),(.912,.323,-1.18),(.912,.323,2.21),(-.912,.323,2.21),(0,1,0))
    for x in (-.562,.562):
        for z in (-.245,1.368):
            tube(body[GRILLE],(x,1.590,z),(x,1.661,z),.033,8)
        tube(body[GRILLE],(x,1.660,-.245),(x,1.660,1.368),.024,9)
    quad(body[GRILLE],(-.84,.326,.732),(.84,.326,.732),(.84,.754,.732),(-.84,.754,.732),(0,0,1))
    return body


def door_mesh(side):
    part = channels()
    a,b = DOOR
    for i in range(24):
        zs = [a+.006+(b-a-.012)*k/24. for k in (i,i+1)]
        p,q = [section(z,side)[1:] for z in zs]
        skin(part[PAINT],p,q,(side,0,0))
        inner_p = [(x-side*.064,y,z) for x,y,z in p]
        inner_q = [(x-side*.064,y,z) for x,y,z in q]
        skin(part[GRILLE],inner_p,inner_q,(-side,0,0))
        quad(part[SEAM],p[-1],q[-1],inner_q[-1],inner_p[-1],(0,1,0))
        tops = [upper(max(z,-.706),side) for z in zs]
        u,v = [(x,y-.016,z) for (x,y,_),z in zip(tops,zs)]
        quad(part[GLASS],p[-1],q[-1],v,u,(side,0,0))
    for z,direction in ((a+.006,-1),(b-.006,1)):
        outer = section(z,side)[1:]
        inner = [(x-side*.064,y,z) for x,y,z in outer]
        skin(part[SEAM],outer,inner,(0,0,direction))
    tube(part[DARK],(side*.973,1.004,-.853),(side*1.069,1.056,-.91),.032,12)
    tube(part[GRILLE],(side*1.069,1.056,-.91),(side*1.137,1.172,-.954),.021,12)
    tube(part[GRILLE],(side*1.020,.912,.303),(side*1.024,.912,.451),.010,10)
    return part


def cockpit():
    part = channels()
    for side in (-1,1):
        for z in (-.18,.433):
            x = side*.51
            profile = ((-.259,.505),(-.102,.537),(.127,.526),(.238,.476),(.195,.403),(-.189,.408))
            skin(part[SEAT],[(x-.225,y,z+t) for t,y in profile],[(x+.225,y,z+t) for t,y in profile],(0,1,0))
            p,q = ([(x+k,.468,z+.163),(x+k,.951,z+.201),(x+k,1.067,z+.286),
                    (x+k,1.052,z+.327),(x+k,.503,z+.246)] for k in (-.221,.221))
            skin(part[SEAT],p,q,(0,0,-1))
    return part


def lamps(front, side):
    part = channels()
    x = side*(.578 if front else .749)
    z,d = (-2.350,-1) if front else (2.351,1)
    y = .661 if front else .734
    w,h = (.152,.092) if front else (.125,.103)
    def surround(width,height,r,offset):
        row = []
        for index,(sx,sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
            for j in range(5):
                angle = pi*.5*(index+j/4.)
                row.append((x+sx*(width-r)+r*cos(angle),y+sy*(height-r)+r*sin(angle),z+d*offset))
        return row+[row[0]]
    rings = [surround(w+dw,h+dw,r,t) for dw,r,t in
             ((.008,.041,-.026),(.001,.037,.014),(-.009,.030,.025),(-.016,.026,.026),(-.026,.022,.004))]
    for j,mat in enumerate((DARK,GRILLE,TITANIUM,SEAM)):
        skin(part[mat],rings[j],rings[j+1],(0,0,d))
    part[GRILLE].face(rings[-1][:-1],(0,0,d))
    if front:
        # Two projector barrels, turned aluminium land and a convex centre.
        for cx in (x-.059,x+.059):
            def ring(r,t):
                return [(cx+cos(k*pi/10)*r,y+.001+sin(k*pi/10)*r,z+d*t) for k in range(21)]
            radii = ((.051,.004),(.046,.024),(.041,.026),(.037,.012),(.029,.014),(.021,.018))
            for j,mat in enumerate((SEAM,ALLOY,TITANIUM,DARK,HEAD)):
                skin(part[mat],ring(*radii[j]),ring(*radii[j+1]),(0,0,d))
            part[HEAD].face(ring(.021,.018)[:-1],(0,0,d))
        rectangular_panel(part[HEAD],x-.109,x+.109,y+.053,y+.063,z+d*.021,d,.004)
        rectangular_panel(part[REFLECTOR],x-.109,x+.109,y-.063,y-.052,z+d*.021,d,.004)
    else:
        for row in (-.02,.006,.032):
            rectangular_panel(part[TAIL],x-.085,x+.085,y+row-.008,y+row+.008,z+d*.018,d,.005)
    if not front:
        rectangular_panel(part[REVERSE],x-.051,x+.051,y-.073,y-.044,z+d*.012,d,.006)
        rectangular_panel(part[REFLECTOR],x-.058,x+.058,y+.050,y+.074,z+d*.012,d,.006)
    return part


def main():
    OUT.mkdir(parents=True,exist_ok=True)
    materials = json.loads(json.dumps(MATERIALS))
    for material in materials:
        material['pbrMetallicRoughness'].pop('baseColorTexture',None)
    parts = {'UtilityBody':surfaces_from(body_mesh()),'ServiceCabin':surfaces_from(cockpit())}
    for side,suffix in ((-1,'L'),(1,'R')):
        door = f'DoorSkin{suffix}'
        parts[door] = surfaces_from(door_mesh(side))
        for front,key,guide in ((True,'HeadLamp',HEAD),(False,'TailLamp',TAIL)):
            whole = lamps(front,side)
            for tag,channel in (('Guide',guide),('Reverse',REVERSE),('Indicator',REFLECTOR)):
                if whole[channel].indices:
                    part = channels()
                    part[channel],whole[channel] = whole[channel],part[channel]
                    parts[f'{key}{suffix}_{tag}'] = surfaces_from(part)
            parts[f'{key}{suffix}_Housing'] = surfaces_from(whole)
    base = 'kestrel_s6_utility'
    totals = write_model(OUT,base,parts,materials,SOCKETS,'NightGrid Kestrel S6 utility coachwork',binary=True)
    output = OUT / f'{base}.glb'
    manifest = {'family':'kestrel_s6','author':'NightGrid Afterhours','units':'metres','forward':'-Z','up':'+Y',
                'source':'tools/art/author_kestrel_utility.py','triangles':totals,'sockets':SOCKETS,
                'files':{output.name:{'sha256':sha256(output.read_bytes()).hexdigest()}}}
    (OUT/'source.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf-8',newline='\n')


if __name__ == '__main__':
    main()
