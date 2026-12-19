"""Offline landform passes in metres. No RNG, no edits to the road graph."""
import cv2
import numpy as np
from cascadia_survey import SEA, STEP, drainage, signed_distance


def smooth(a,b,v):
    t=np.clip((v-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)


def coast_profile(dry,x,z,dist,sites,hills,broad,fold,stone):
    """Retreat weak outer beds. Keep every existing corridor and port bank."""
    # The northern, western and eastern reference polygons continue beyond
    # the surveyed raster. Expose the shelf *inside* its last full tile.
    rim=np.minimum(np.minimum(x-x.min(),x.max()-x),np.minimum(z-z.min(),z.max()-z))
    free=smooth(94,162,dist)*smooth(1040,1390,np.hypot(x,z))
    for a,b in sites.values():
        free*=smooth(264,432,np.hypot(x-a,z-b))
    for a,_,b in hills:
        free*=smooth(104,181,np.hypot(x-a,z-b))
    # Recesses at cross faults and windward coves. Resist the long folded
    # spurs. Back the existing eastern inlet with softer mud terraces.
    depth=np.minimum(rim,signed_distance(dry))
    wave_cut=.5+.5*np.cos(.0051*x+.0039*z+.69*broad)
    spur=np.abs(np.sin((.57*x-.82*z+39*fold)*.0094))
    weakness=np.clip(.51*wave_cut+.33*spur+.24*broad+.13*fold+.036*stone,0.,1.)
    # Each cove is a recess in an existing bank. No channel is drawn
    # through the interior. Resolve the short wavelengths in relief().
    recess=np.zeros_like(x)
    for a,b,rx,rz,amount in [(-930,-2690,520,680,122),(1210,-3770,500,750,107),
                             (4560,-3540,1050,630,136),(7380,-1850,790,840,145),
                             (4590,4500,660,670,103),(1290,6590,610,740,116),
                             (-560,2190,520,910,90),(3110,1770,650,800,71)]:
        recess+=amount*(1-smooth(0.,1.,np.hypot((x-a)/rx,(z-b)/rz)))
    cut=free*(12+weakness**1.6*116+recess)
    cut=np.maximum(cut,free*(56+29*weakness)*(1-smooth(80,180,rim)))
    return dry & (depth>cut)


def relief(h,x,z,dry,sites,hills,dist,deck,yard,fold,stone,micro):
    def zone(name,rx,rz):
        a,b=sites[name]
        return 1-smooth(.38,1.05,np.hypot((x-a)/rx,(z-b)/rz))

    # Masks are centred on projected sites, independent of the atlas drawing.
    north=zone("redwood-heights",2500,2040)
    ash=zone("ashford",1720,1570)
    south=zone("silica-valley",1660,1160)
    delta=zone("delta-junction",1750,1370)
    fen=zone("saltmere",1460,1490)
    port=zone("ironhaven",1070,1190)
    coastal=signed_distance(dry)
    # Protect all road beds including span toes, turning circles, freight
    # pads, the existing city cutout, the navigation gates and crest pins.
    keep=smooth(18,47,dist)*(1-yard)*smooth(255,310,np.maximum(abs(x),abs(z)))
    for a,b in sites.values():
        keep*=smooth(66,115,np.maximum(abs(x-a),abs(z-b)))
    for a,_,b in hills:
        keep*=smooth(13,46,np.hypot(x-a,z-b))
    baseline=h.copy()
    # The fold axes follow two fault trends. Truncate their spurs in the
    # existing southern valley and leave room for the low delta terrace.
    cross=.57*x-.82*z+43*fold+9*stone
    oblique=.85*x+.52*z+27*fold
    ribs=(1-np.abs(np.sin(cross*.0094)))**2
    facets=(1-np.abs(np.sin(oblique*.021)))**3
    ridges=(8+32*north+18*ash)*(ribs*.76+facets*.24)
    upland=smooth(19,140,coastal)*smooth(28,142,dist)*(1-fen)*(1-south*.87)*(1-delta*.82)
    h=h*(1-.42*south-.51*delta)*(1-.13*upland)+ridges*upland
    # Low interfluves between existing creeks. No new mapped river courses.
    bench=delta*smooth(48,123,dist)*smooth(24,85,coastal)
    h+=bench*(1.6*fold-1.2*(1-smooth(.0,.24,np.abs(stone))))
    # A small asymmetric fillet and drainage swale follow dry road fills.
    swale=smooth(11,15,dist)*(1-smooth(15,24,dist))*dry
    ditch=np.minimum(.27,np.maximum(0,h-SEA-.27))*swale
    h-=ditch
    # Move a limited amount of material downhill per rain cycle. Use
    # contributing area rather than raw slope as a proxy for discharge.
    rockiness=np.clip(.22+.59*north+.24*ash+.18*port+.23*stone,0,1)
    talus=np.zeros_like(h)
    sediment=np.zeros_like(h)
    for cycle in range(3):
        area,_,slope=drainage(h)
        power=np.log1p(area)*np.minimum(slope,1.6)
        load=np.minimum(.39,power*.12)*(1-.48*rockiness)*smooth(SEA+.13,2.,h)
        load*=dry*keep
        solid=np.maximum(0,slope-(.61+.36*rockiness))
        creep=np.minimum(.74,solid*STEP*.16)*dry*keep
        # Partition discharge over available downhill faces. Edges are
        # closed and excluded from the balance, no wrap across the map.
        inward=np.zeros_like(h)
        load[[0,-1],:]=0
        load[:,[0,-1]]=0
        creep[[0,-1],:]=0
        creep[:,[0,-1]]=0
        flux=np.zeros_like(h)
        for axis in (0,1):
            for step in (-1,1):
                flux+=np.maximum(0,h-np.roll(h,step,axis))
        unit=(load+creep)/np.maximum(.0001,flux)
        for axis in (0,1):
            for step in (-1,1):
                inward+=np.roll(unit*np.maximum(0,h-np.roll(h,step,axis)),-step,axis)
        deposited=inward*(1.-.44*smooth(.02,.74,slope))
        sediment+=deposited
        talus+=creep
        h+=deposited-load-creep
    # Fill shallow erosional pits only. Hard rock basins can retain sinks.
    floor=cv2.morphologyEx(h,cv2.MORPH_CLOSE,np.ones((3,3),'u1'))
    h+=np.minimum(1.05,floor-h)*.77*upland
    # Change the coast only inside a narrow band. Signed-distance warping
    # bends the original segments while retaining the occupied banks.
    shift=10*fold+5*stone+1.5*micro
    tide=coastal+shift*(1-port*.89)
    exposure=np.clip(.35+.4*north+.31*rockiness+.42*stone-.5*fen-.47*delta,0.,1.)
    tidal=1-smooth(9,42,np.abs(coastal))
    # Protect the six anchored outcrops where they rise into the wave band.
    tidal*=1-smooth(6.,25.,baseline)
    shelf=SEA+np.maximum(-2.65,tide*(.043+.24*exposure))
    shelf+=.17*micro+.33*stone
    h=h*(1-tidal)+shelf*tidal
    h=np.maximum(-3.8,h)
    # Saltmere creeks already in the survey are allowed to collect silt.
    area,_,slope=drainage(h)
    wet=np.clip(.19*np.log1p(area)+.52*sediment,0,1)
    wet=cv2.GaussianBlur(wet,(5,5),.92)
    riparian=wet*(1-smooth(.03,.56,slope))
    h-=riparian*np.minimum(.64,np.maximum(h-SEA-.28,0))*smooth(16,56,dist)
    h=h*keep+baseline*(1-keep)-ditch*(1-keep)*smooth(12.,15.,dist)
    h=np.round(np.minimum(h,161.),2).astype("f")
    # Ecology follows the deposited, protected bed rather than the input.
    distance=signed_distance(h>SEA)
    dz,dx=np.gradient(h,STEP)
    grade=np.hypot(dx,dz)
    low=1-smooth(-.28,2.,h)
    mud=np.clip((.92*fen+.83*delta+.22*ash)*low+.66*riparian*(fen+delta),0,1)
    trees=np.clip(north+ash*.83+.25*fold+.47*riparian-.25,0,1)
    trees*=smooth(4.,32.,distance)*smooth(9.,29.,dist)*(1-yard)
    beach=(1-smooth(3.,25.,np.abs(distance)))*(1-smooth(.13,.59,grade))
    beach*=1-np.clip(mud+port+exposure*.6,0,1)
    water=np.clip(riparian+.25*sediment+.52*low,0,1)
    masks=np.rint(np.clip(np.stack([mud,trees,beach,water],-1),0,1)*255).astype("u1")
    return h,masks,talus,distance


def subdivide(block,step,wet,dist,erosion):
    """Split each original triangle four ways. Preserve boundary midpoints
    and all intertidal and road-edge cells on the original linear surface.
    Refinement heights use 5 mm units so half-centimetre ties are exact."""
    def interp(a):
        b=np.empty((65,65),"f")
        a=a.astype("f")
        b[::2,::2]=a
        b[::2,1::2]=(a[:,:-1]+a[:,1:])*.5
        b[1::2,::2]=(a[:-1]+a[1:])*.5
        b[1::2,1::2]=(a[:-1,1:]+a[1:,:-1])*.5
        return b
    grid=np.empty((65,65),dtype=block.dtype)
    for k in ("dx","dz","grass","yard"):
        grid[k]=np.rint(interp(block[k]))
    base=interp(block["y"])*.01
    v,u=np.mgrid[0:65,0:65]
    fade=smooth(0,4,np.minimum.reduce([u,v,64-u,64-v]))
    fade*=smooth(14,24,interp(dist))*smooth(16,38,interp(wet))
    fade*=smooth(1.,3.,base)
    micro=interp(erosion)
    amp=.057+.068*np.minimum(micro,1)
    displaced=fade*amp*(.42*np.sin(1.51*u+.51*v)+.58*np.cos(1.83*v-.62*u))
    displaced[::2,::2]=0
    refined=base+displaced
    grid["y"]=np.rint(refined*200)
    dz,dx=np.gradient(displaced,step*.5)
    for k,g in (("dx",dx),("dz",dz)):
        grid[k]=np.clip(np.rint(grid[k]+40*g),-127,127)
    return grid
