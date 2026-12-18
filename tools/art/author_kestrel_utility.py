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
        for a,b in zip(across,across[1:]):
            p,q = bonnet(z,a),bonnet(z,b)
            for bottom,top,channel in ((0.,.36,GRILLE),(.36,.75,PAINT),(.75,1.,PAINT)):
                def edge(vertex,v):
                    x,y,z = vertex
                    return (x*(.94+.06*v), FLOOR+(y-FLOOR)*v,
                            z-facing*.074*(1.-v)*(1.-abs(x)))
                quad(body[channel],edge(p,bottom),edge(q,bottom),edge(q,top),edge(p,top),(0,0,facing))
        if front:
            for x in (-.623,.623):
                rectangular_panel(body[DARK],x-.076,x+.076,.358,.497,-2.352,-1,.021)
            rectangular_panel(body[TITANIUM],-.676,.676,.318,.351,-2.356,-1,.012)
            rectangular_panel(body[GRILLE],-.431,.431,.548,.737,-2.36,-1,.036)
            for i in range(5):
                y = .568+.031*i
                rectangular_panel(body[DARK],-.407,.407,y,y+.007,-2.367,-1,.003)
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
        if facing < 0:
            for a,b in ((-.71,-.24),(-.03,.55)):
                p,q = [tuple(v+off for v,off in zip(glass(u,.205),(0.,.004,-.012))) for u in (a,b)]
                tube(body[DARK],p,q,.007,6)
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
    tube(part[DARK],(side*.972,1.017,-.812),(side*1.116,1.094,-.742),.025,10)
    tube(part[GRILLE],(side*1.068,1.102,-.74),(side*1.217,1.102,-.74),.069,16)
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
    for a,b in zip((-.82,-.61,-.31,0.,.31,.61),(-.61,-.31,0.,.31,.61,.82)):
        quad(part[GRILLE],(a,.997,-1.120),(b,.997,-1.120),(b,.890,-.826),(a,.890,-.826),(0,1,0))
    points = [(-.52+.171*cos(i*pi/12),.923+.174*sin(i*pi/12),-.778+.038*sin(i*pi/12)) for i in range(25)]
    for a,b in zip(points,points[1:]):
        tube(part[DARK],a,b,.018,7)
    return part


def lamps(front, side):
    part = channels()
    x = side*(.578 if front else .749)
    z,d = (-2.350,-1) if front else (2.351,1)
    y = .661 if front else .734
    w,h = (.152,.092) if front else (.125,.103)
    rectangular_panel(part[GRILLE],x-w,x+w,y-h,y+h,z,d,.041)
    rectangular_panel(part[ALLOY],x-w+.021,x+w-.021,y-h+.019,y+h-.019,z+d*.007,d,.025)
    rectangular_panel(part[HEAD if front else TAIL],x-w+.044,x+w-.044,y-.033,y+.037,z+d*.013,d,.020)
    if front:
        rectangular_panel(part[REFLECTOR],x-.086,x+.086,y-.063,y-.046,z+d*.015,d,.006)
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
