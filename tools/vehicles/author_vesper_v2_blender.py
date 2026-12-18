#!/usr/bin/env python3
"""Vesper V2: original 2-seat convertible full-car asset study for NightGrid.

Use:
  blender --background --python-exit-code 1 --python tools/vehicles/author_vesper_v2_blender.py -- --output-dir out/vesper-v2

Creates editable high/low detail Blender collections; separately exported
LOD0/LOD1 GLBs; offline Workbench reference shots and SHA manifest. This is
NOT an integrated/drivable vehicle or completed Class-A automotive sculpt.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bezier_surface import tessellate
from vehicle_body_surface import (
    width_shoulder, arch_lower_boundary, body_surface_point, STATIONS,
    side_panel as sculpt_side, top_panel as sculpt_top,
    fascia as sculpt_fascia, wheel_liner as sculpt_liner,
    tire_cross_section as sculpt_tire, continuity_metrics,
)

import bpy
from mathutils import Vector, Matrix

# +Y is up, -Z is the front of the car; physical units are metres.
LENGTH = 4.38
WIDTH = 1.92
WHEELBASE = 2.71
AXLES = (-1.38, 1.33)
WHEEL_Y = 0.365
WHEEL_X = 0.805
RADIUS = 0.365

SOCKETS = {
    "WheelFL": (-WHEEL_X, WHEEL_Y, AXLES[0]),
    "WheelFR": ( WHEEL_X, WHEEL_Y, AXLES[0]),
    "WheelRL": (-WHEEL_X, WHEEL_Y, AXLES[1]),
    "WheelRR": ( WHEEL_X, WHEEL_Y, AXLES[1]),
    "SeatDriver": (-0.400, 0.62, 0.17),
    "SeatPassenger": (0.400, 0.62, 0.17),
    "CameraDriver": (-0.400, 1.12, 0.13),
    "DoorHingeL": (-0.78, 0.80, -0.53),
    "DoorHingeR": (0.78, 0.80, -0.53),
    "RoofStow": (0.0, 0.96, 0.85),
    "RoofPivotL": (-0.66, 0.95, 0.69),
    "RoofPivotR": (0.66, 0.95, 0.69),
    "HeadlampL": (-0.63, 0.83, -1.91),
    "HeadlampR": (0.63, 0.83, -1.91),
    "TaillampL": (-0.58, 0.69, 2.22),
    "TaillampR": (0.58, 0.69, 2.22),
    "AudioMotor": (0.0, 0.44, 1.27),
}
PALETTE = {
    "VesperPetrolBlue": ((0.020, 0.134, 0.160), 0.66, 0.24),
    "VesperCopper": ((0.48, 0.235, 0.085), 0.72, 0.31),
    "DarkComposite": ((0.021, 0.027, 0.032), 0.10, 0.64),
    "SoftTopStowed": ((0.044, 0.047, 0.057), 0.0, 0.93),
    "CabinLeather": ((0.095, 0.107, 0.124), 0.0, 0.79),
    "SatinAlloy": ((0.45, 0.51, 0.54), 0.89, 0.30),
    "TireRubber": ((0.016, 0.018, 0.021), 0.0, 0.94),
    "BrakeRotor": ((0.11, 0.13, 0.14), 0.82, 0.55),
    "BrakeCaliper": ((0.56, 0.20, 0.050), 0.48, 0.41),
    "Glazing": ((0.12, 0.24, 0.27), 0.0, 0.11),
    "LightWhite": ((0.67, 0.85, 0.94), 0.0, 0.17),
    "LightRed": ((0.51, 0.035, 0.045), 0.0, 0.16),
}
MATERIALS = {}
ACTIVE_COLLECTION = None


def collection(name):
    result=bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(result)
    return result


def material(name, rgb, metal=0.0, rough=0.5, alpha=1.0):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*rgb, alpha)
    m.use_nodes=True
    bsdf=next(n for n in m.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value=(*rgb,alpha)
    bsdf.inputs["Metallic"].default_value=metal
    bsdf.inputs["Roughness"].default_value=rough
    bsdf.inputs["Alpha"].default_value=alpha
    if metal>0.1 and "Coat Weight" in bsdf.inputs and name=="VesperPetrolBlue":
        bsdf.inputs["Coat Weight"].default_value=0.48
        bsdf.inputs["Coat Roughness"].default_value=0.14
    if alpha < 1:
        if hasattr(m,"surface_render_method"):
            m.surface_render_method="DITHERED"
        elif hasattr(m,"blend_method"):
            m.blend_method="BLEND"
    if name in ("LightWhite","LightRed"):
        key="Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
        if key in bsdf.inputs:
            bsdf.inputs[key].default_value=(*rgb,1)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value=0.5
    return m


def attach(obj, name, mat, col=None):
    col=col or ACTIVE_COLLECTION
    obj.name=name
    for orig in list(obj.users_collection):
        orig.objects.unlink(obj)
    col.objects.link(obj)
    if mat is not None:
        obj.data.materials.append(MATERIALS[mat])
    return obj


def mesh(name, verts, faces, mat, col=None, smooth=True):
    data=bpy.data.meshes.new(name)
    data.from_pydata([tuple(v) for v in verts],[],[tuple(f) for f in faces])
    data.update()
    obj=bpy.data.objects.new(name,data)
    (col or ACTIVE_COLLECTION).objects.link(obj)
    obj.data.materials.append(MATERIALS[mat])
    for poly in data.polygons:
        poly.use_smooth=smooth
    # Reproducible provisional UV coordinates; not a production bake atlas.
    layer=data.uv_layers.new(name="UVMap")
    for p in data.polygons:
        for loop_idx in p.loop_indices:
            v=data.vertices[data.loops[loop_idx].vertex_index].co
            layer.data[loop_idx].uv=((v.x+1.25)/2.5,(v.z+2.4)/4.8)
    return obj


def add_manufactured_thickness(obj, high=False, thickness=.005):
    """Represent sheet metal as a real open-edge closed shell.

    The exported high/LOD meshes may not have paper-thin fenders or hoods.
    Keep the outside surface untouched; thickness runs inward. Modifiers stay
    editable in the native Blender master, then evaluated by glTF export.
    """
    modifier=obj.modifiers.new("Panel sheet metal and rolled edge","SOLIDIFY")
    modifier.thickness=thickness
    modifier.offset=-1.0
    modifier.use_rim=True
    modifier.use_even_offset=True
    if high:
        bevel=obj.modifiers.new("Submillimeter stamped edge light","BEVEL")
        bevel.width=min(thickness*.25,.0015)
        bevel.segments=2
    return obj


def box(name, loc, dims, mat, bevel=0.0, high=False):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    obj=attach(bpy.context.object,name,mat)
    obj.scale=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bevel:
        modifier=obj.modifiers.new("Engineered edge radii","BEVEL")
        # A bevel larger than thin-panel thickness creates subpixel sliver
        # triangles and malformed glTF. Bound radii by the narrowest dimension.
        modifier.width=min(bevel, min(dims)*0.16)
        modifier.segments=4 if high else 2
        if hasattr(modifier,"affect"):
            modifier.affect="EDGES"
        smooth=obj.modifiers.new("Weighted corner normals","WEIGHTED_NORMAL")
        smooth.keep_sharp=True
    return obj


def beam(name,a,b,radius,mat,high=False):
    a,b=Vector(a),Vector(b)
    direction=b-a
    if direction.length<=0.0001: raise ValueError("beam endpoints must differ")
    bpy.ops.mesh.primitive_cylinder_add(vertices=16 if high else 10,
                                       radius=radius,depth=direction.length,
                                       location=(a+b)*0.5)
    obj=attach(bpy.context.object,name,mat)
    obj.rotation_euler=direction.to_track_quat('Z','Y').to_euler()
    return obj


def ring(name, center, major, minor, mat, high=False, rotation=(0,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_segments=42 if high else 20,
                                    minor_segments=12 if high else 7,
                                    location=center,rotation=rotation,
                                    major_radius=major,minor_radius=minor)
    return attach(bpy.context.object,name,mat)


def socket(name,location):
    ob=bpy.data.objects.new(name,None)
    ob.empty_display_type='ARROWS'
    ob.empty_display_size=.06
    ob.location=location
    ACTIVE_COLLECTION.objects.link(ob)
    return ob


def smooth_profile(z):
    """All exterior assemblies share the same original design stations."""
    return width_shoulder(z)


def wheel_arch_y(z):
    return arch_lower_boundary(z)


def panel(name,sign,z0,z1,steps,mat):
    """Sculpted multi-station flank with real cutout and rounded shoulders."""
    source=sculpt_side(z0,z1,sign,max(steps,16),12 if steps>30 else 7)
    return add_manufactured_thickness(
        mesh(name,source.positions,source.faces,mat),
        high=steps>30,thickness=.006)


def bezier_deck(name,z0,z1,front,back,center_bulge,detail,mat):
    """Unified C1 Hermite sheet: camber, stamped creases and rear tonneau humps.

    Former independent half-patches were flat and did not fit side shoulder
    curves. Keep the legacy function signature for the authoring script.
    """
    source=sculpt_top(z0,z1,30 if detail>=20 else 16,
                      60 if detail>=20 else 28)
    return add_manufactured_thickness(
        mesh(name,source.positions,source.faces,mat),
        high=detail>=20,thickness=.005)


def _oval_lamp_band(name,x,z,scale_outer,scale_inner,outer_lift,inner_lift,
                    material_name,high=False):
    count=32 if high else 20
    vertices=[];faces=[]
    for radius,lift in ((scale_outer,outer_lift),(scale_inner,inner_lift)):
        for i in range(count):
            t=2*math.pi*i/count
            xx=x+.20*radius*math.cos(t)
            zz=z+.12*radius*math.sin(t)
            wx,_=width_shoulder(zz)
            yy=body_surface_point(zz,xx/wx)[1]+lift
            vertices.append((xx,yy,zz))
    for i in range(count):
        next_i=(i+1)%count
        faces.append((i,next_i,count+next_i,count+i))
    return mesh(name,vertices,faces,material_name)


def _oval_lamp_plate(name,x,z,radius,lift,material_name,high=False):
    count=32 if high else 20
    vertices=[]
    for i in range(count):
        t=2*math.pi*i/count
        xx=x+.20*radius*math.cos(t)
        zz=z+.12*radius*math.sin(t)
        wx,_=width_shoulder(zz)
        yy=body_surface_point(zz,xx/wx)[1]+lift
        vertices.append((xx,yy,zz))
    wx,_=width_shoulder(z)
    vertices.append((x,body_surface_point(z,x/wx)[1]+lift+.007,z))
    faces=[(i,(i+1)%count,count) for i in range(count)]
    return mesh(name,vertices,faces,material_name)


def lamp(name,x,z,y,mat,high=False,rear=False):
    """Manufacturable lamp pockets with fitted bezel, lens, LED light guides."""
    if rear:
        # Rear units are housed inside the convex tail fascia rather than
        # suspended off the old squared-off crash-cover slab.
        # A measured narrow horizontal module fits within the .75m rear
        # shoulder (the old .407m lamps overhung both outer quarters).
        box(name+"_TailPocket",(x,.690,2.225),(.298,.067,.021),
            "DarkComposite",.010,high)
        box(name+"_RedLens",(x,.693,2.239),(.258,.040,.012),
            mat,.005,high)
        box(name+"_LightGuide",(x,.697,2.249),(.224,.009,.007),
            mat,.002,high)
        box(name+"_Indicator",(x+(1 if x>0 else -1)*.113,.685,2.247),
            (.022,.021,.007),"VesperCopper",.003,high)
        return
    _oval_lamp_band(name+"_RubberSeal",x,z,1.0,.86,.007,.010,
                    "DarkComposite",high)
    _oval_lamp_band(name+"_Reflector",x,z,.87,.63,.011,.013,
                    "SatinAlloy",high)
    _oval_lamp_plate(name+"_PolycarbonateLens",x,z,.81,.020,
                     "Glazing",high)
    # Three small real projector internals behind the front glazing.
    count=3 if high else 2
    for index in range(count):
        u=index-(count-1)/2
        xx=x+u*.069
        zz=z+.006
        wx,_=width_shoulder(zz)
        level=body_surface_point(zz,xx/wx)[1]
        bpy.ops.mesh.primitive_uv_sphere_add(
            segments=16 if high else 10,ring_count=8 if high else 6,
            location=(xx,level+.018,zz))
        obj=attach(bpy.context.object,name+"_Projector"+str(index),
                   "LightWhite")
        obj.scale=(.026,.006,.022)
    # Fitted edge DRL, not a detached billboard rectangle.
    count=15 if high else 9
    points=[]
    for i in range(count):
        t=math.pi*(.03+.94*i/(count-1))
        xx=x+.172*math.cos(t)
        zz=z-.092*math.sin(t)
        wx,_=width_shoulder(zz)
        yy=body_surface_point(zz,xx/wx)[1]+.025
        points.append((xx,yy,zz))
    for i in range(len(points)-1):
        beam(name+"_DRL"+str(i),points[i],points[i+1],.0045,mat,high)


def tire_and_brake(name,sign,axle,high=False):
    """Closed sidewalls, molded tread shoulder and actual exposed rim depth."""
    x=sign*WHEEL_X
    at=(x,WHEEL_Y,axle)
    tire=sculpt_tire(axle,x,56 if high else 32)
    mesh(name+"_ClosedTire",tire.positions,tire.faces,"TireRubber")
    ring(name+"_RimLip",(x+sign*.094,WHEEL_Y,axle),.232,.012,
         "SatinAlloy",high,(0,math.pi/2,0))
    # Rotor is recessed under the sculpted spoke plane.
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=40 if high else 24,radius=.194,depth=.025,
        location=(x-sign*.035,WHEEL_Y,axle),rotation=(0,math.pi/2,0))
    attach(bpy.context.object,name+"_Rotor","BrakeRotor")
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=40 if high else 24,radius=.092,depth=.135,
        location=at,rotation=(0,math.pi/2,0))
    attach(bpy.context.object,name+"_Hub","SatinAlloy")
    count=12 if high else 9
    for n in range(count):
        t=2*math.pi*n/count
        verts=[]
        for radius,twist,depth,fraction in ((.066,.0,.062,.137),(.152,.10,.082,.106),(.233,.235,.095,.063)):
            for k,back in ((-1,0),(1,0),(1,.025),(-1,.025)):
                phi=t+twist+fraction*k
                verts.append((x+sign*(depth-back),WHEEL_Y+radius*math.sin(phi),axle+radius*math.cos(phi)))
        faces=[(j+i,j+(i+1)%4,j+4+(i+1)%4,j+4+i) for i in range(4) for j in (0,4)]
        if sign<0:
            faces=[face[::-1] for face in faces]
        mesh(name+"_Spoke"+str(n),verts,faces,"SatinAlloy",smooth=False)
    ring(name+"_HubTrim",(x+sign*.072,WHEEL_Y,axle),.062,.006,"VesperCopper",high,(0,math.pi/2,0))
    box(name+"_Caliper",(x-sign*.041,WHEEL_Y+.12,axle-.19),
        (.105,.10,.090),"BrakeCaliper",.012,high)


def sculpt_bucket_seat(name,x,high=False):
    """Soft upholstered 3D cushions and bolsters, not stacked rigid cuboids."""
    width_steps=16 if high else 9
    length_steps=16 if high else 9
    verts=[];faces=[]
    stride=width_steps+1
    for j in range(length_steps+1):
        v=j/length_steps
        z=-.175+.60*v
        for i in range(width_steps+1):
            u=-1+2*i/width_steps
            side_bolster=.047*math.exp(-((abs(u)-.78)/.17)**2)
            y=.555+.012*v+.023*u*u+side_bolster
            verts.append((x+.255*u,y,z))
    for j in range(length_steps):
        for i in range(width_steps):
            a=j*stride+i
            faces.append((a,a+1,a+1+stride,a+stride))
    mesh(name+"_CushionPadded",verts,faces,"CabinLeather")
    box(name+"_CushionFrame",(x,.505,.12),(.51,.070,.60),
        "DarkComposite",.015,high)
    verts=[];faces=[]
    for j in range(length_steps+1):
        v=j/length_steps
        y=.654+.425*v
        extent=.255-.030*v
        for i in range(width_steps+1):
            u=-1+2*i/width_steps
            # Two raised side bolsters and lumbar contour. This is a sculpted
            # front-facing surface; rear structure stays separate.
            bolster=.064*math.exp(-((abs(u)-.84)/.18)**2)
            lumbar=.028*math.sin(math.pi*v)
            z=.392+.096*v-.045*lumbar/.028 - bolster
            verts.append((x+extent*u,y,z))
    for j in range(length_steps):
        for i in range(width_steps):
            a=j*stride+i
            faces.append((a,a+1,a+1+stride,a+stride))
    mesh(name+"_BackrestSculpted",verts,faces,"CabinLeather")
    box(name+"_BackrestFrame",(x,.863,.517),(.465,.415,.095),
        "DarkComposite",.027,high)
    box(name+"_Headrest",(x,1.092,.520),(.305,.128,.14),
        "CabinLeather",.042,high)
    # One copper seat-belt buckle, visible in roof-down views.
    box(name+"_HarnessCatch",(x-.235,.626,.284),(.029,.058,.033),
        "VesperCopper",.006,high)


def laminated_windscreen(corners,thickness=.010):
    """A sided glazing volume that can be reliably inspected in a 360 view."""
    verts=list(corners)+[(x,y,z+thickness) for x,y,z in corners]
    faces=[(0,1,2,3),(7,6,5,4)]
    for i in range(4):
        j=(i+1)%4
        faces.append((i,j,j+4,i+4))
    return mesh("WindscreenLaminated",verts,faces,"Glazing",smooth=False)


def build_geometry(col,high,socket_prefix=''):
    global ACTIVE_COLLECTION
    ACTIVE_COLLECTION=col
    span=60 if high else 25
    for side,name in ((-1,"Left"),(1,"Right")):
        panel("FrontWing"+name,side,-2.18,-.779,span,"VesperPetrolBlue")
        panel("DoorSkin"+name,side,-.772,.700,span,"VesperPetrolBlue")
        panel("RearQuarter"+name,side,.707,2.18,span,"VesperPetrolBlue")
    # Common station splines make each long hood/rear-deck edge meet its
    # own fender shoulder. High resolution adds curvature, not bulk boxes.
    bezier_deck("ForwardBonnet",-2.18,-.78,0,0,0,
                24 if high else 10,"VesperPetrolBlue")
    bezier_deck("RearTonneau",.70,2.18,0,0,0,
                24 if high else 10,"VesperPetrolBlue")
    # Curved body-color fascia skins and correctly inset grille openings.
    front=sculpt_fascia(True,58 if high else 28,18 if high else 10)
    rear=sculpt_fascia(False,58 if high else 28,18 if high else 10)
    add_manufactured_thickness(
        mesh("FrontSculptedFascia",front.positions,front.faces,"VesperPetrolBlue"),
        high,thickness=.005)
    add_manufactured_thickness(
        mesh("RearSculptedFascia",rear.positions,rear.faces,"VesperPetrolBlue"),
        high,thickness=.005)
    # Dark manufactured inner bumper structure (not an opaque replacement shell).
    # Bow the radiator surround with the bumper. Inset slats return into
    # a dark throat and the brightwork follows the aperture around its ends.
    def nose(x, y, over):
        depth=.072*math.sin(math.pi*(y-.26)/.488)*(1-.46*abs(x/.70)**1.5)
        return (x,y,-2.18-depth-over)
    n=48 if high else 30
    rim=[]
    for j in range(n):
        a=j*2*math.pi/n
        def squircle(t):
            return math.copysign(abs(t)**.52,t)
        rim.append(nose(.533*squircle(math.cos(a)),.484+.12*squircle(math.sin(a)),.019))
    for j in range(n):
        beam("CopperSurround%02d"%j,rim[j],rim[(j+1)%n],.007,"VesperCopper",high)
    rings=[(0,.484,-2.26)]
    faces=[]
    for i in range(1,7):
        for j,(x,y,_) in enumerate(rim):
            rings.append(nose(x*i/6,.484+(y-.484)*i/6,.009))
            k=(j+1)%n
            u=1+(i-1)*n
            faces.append((0,u+k,u+j) if i==1 else (u+j-n,u+k-n,u+k,u+j))
    mesh("RecessedIntake",rings,faces,"DarkComposite")
    for line in range(5):
        yy=.413+line*.036
        for j in range(8):
            beam("Louver%d_%d"%(line,j),nose((j-4)*.121,yy,.015),
                 nose((j-3)*.121,yy,.015),.006,"SatinAlloy",high)
    # Close both bumper returns between the spline and the rolled fender.
    from vehicle_body_surface import side_surface_point
    for face,skin,z in (("Nose",front,-2.18),("Tail",rear,2.18)):
        stride=59 if high else 29
        rows=18 if high else 10
        for sign in (-1,1):
            pts=[]
            groups=[]
            for j in range(rows+1):
                edge=skin.positions[j*stride+(stride-1 if sign>0 else 0)]
                pts.extend([edge,side_surface_point(z,sign,j/rows)])
                if j:
                    a=2*j
                    cells=(a-2,a-1,a+1,a) if j!=rows else (a-2,a-1,a)
                    groups.append(cells if (z*sign<0) else tuple(reversed(cells)))
            add_manufactured_thickness(mesh(face+"Return"+str(sign),pts,groups,"VesperPetrolBlue"),
                                      high,thickness=.005)
    # Inset rear valance follows the authored rear-bumper skin; do not use
    # a floating rectangular grille pasted over an otherwise blank tail.
    valance_faces=rear.faces[:(58 if high else 28)*(6 if high else 3)]
    mesh("RearLowerValance",
         [(x,y,z+.006) for x,y,z in rear.positions],
         valance_faces,"DarkComposite")
    box("RearPlateRecess",(0,.617,2.220),(.312,.115,.019),
        "DarkComposite",.010,high)
    box("RearPlateFrame",(0,.617,2.236),(.332,.136,.012),
        "VesperCopper",.003,high)
    for index,offset in enumerate((-.44,-.25,.25,.44)):
        box("RearDiffuserFin"+str(index),(offset,.340,2.232),
            (.013,.108,.096),"DarkComposite",.005,high)
    rear_headrests(high)
    box("Underbody",(0,.33,0),(1.28,.14,3.92),
        "DarkComposite",.035,high)
    for side,label in ((-1,"L"),(1,"R")):
        for z,axle_label in zip(AXLES,("F","R")):
            arch=sculpt_liner(z,side,48 if high else 24)
            mesh("ArchInnerLip"+axle_label+label,arch.positions,arch.faces,
                 "DarkComposite")
    for side,name in ((-1,"L"),(1,"R")):
        box("Sill"+name,(side*.705,.293,0.0),(.086,.066,1.53),"DarkComposite",.025,high)
        # Inner construction and door-card visual make the convertible's
        # side panels read as manufactured assemblies rather than paper shells.
        box("DoorInnerStructuralRib"+name,(side*.681,.575,-.05),
            (.046,.43,1.32),"DarkComposite",.018,high)
        box("DoorInteriorCard"+name,(side*.669,.760,-.12),
            (.019,.19,1.12),"CabinLeather",.012,high)
        box("DoorInteriorGrip"+name,(side*.649,.810,-.28),
            (.024,.030,.265),"VesperCopper",.005,high)
        box("DoorHandlePocket"+name,(side*.845,.862,-.17),
            (.018,.035,.18),"DarkComposite",.008,high)
        box("DoorHandle"+name,(side*.859,.866,-.17),
            (.025,.016,.126),"VesperCopper",.005,high)
        # Real forward aero blade, but no R9 body asset reuse.
        box("FrontLowerBlade"+name,(side*.62,.334,-2.166),(.245,.024,.125),
            "DarkComposite",.006,high)
        beam("DoorMirrorStalk"+name,(side*.827,.878,-.506),(side*.942,.983,-.534),.018,"DarkComposite",high)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=10,
                                            location=(side*.976,.996,-.534))
        cap=attach(bpy.context.object,"DoorMirrorCap"+name,"VesperPetrolBlue")
        cap.scale=(.115,.054,.069)
        lamp("HeadLamp"+name,side*.622,-1.93,.83,"LightWhite",high)
        lamp("TailLamp"+name,side*.58,2.13,.69,"LightRed",high,rear=True)
    # Cabin: actually open above its side rails, not a painted roof.
    box("CabinTub",(0,.465,-.04),(1.46,.11,1.41),"DarkComposite",.065,high)
    box("CabinBackBulkhead",(0,.72,.67),(1.46,.52,.065),"DarkComposite",.040,high)
    box("Dashboard",(0,.855,-.68),(1.45,.205,.24),"DarkComposite",.055,high)
    box("DigitalCluster",(-.405,.938,-.771),(.30,.085,.008),
        "LightWhite",.012,high)
    box("CenterConsole",(0,.61,.04),(.23,.19,1.12),"DarkComposite",.05,high)
    box("ConsoleCopperSwitch",(0,.73,-.15),(.09,.024,.22),"VesperCopper",.015,high)
    for side,name in ((-1,"L"),(1,"R")):
        x=side*.397
        sculpt_bucket_seat("Seat"+name,x,high)
        beam("RollHoopUp"+name,(x-.165,.94,.74),(x-.132,1.205,.72),
             .027,"SatinAlloy",high)
        beam("RollHoopCrown"+name,(x-.132,1.205,.72),(x+.132,1.205,.72),
             .026,"SatinAlloy",high)
        beam("RollHoopDown"+name,(x+.132,1.205,.72),(x+.165,.94,.74),
             .027,"SatinAlloy",high)
    # Windshield is a real four-corner transparent pane with separately authored frame.
    corners=[(-.719,.954,-.823),(.719,.954,-.823),
             (.630,1.310,-.512),(-.630,1.310,-.512)]
    laminated_windscreen(corners)
    for i,j in [(0,3),(3,2),(2,1),(1,0)]:
        beam("WindshieldFrame"+str(i),corners[i],corners[j],.022,
             "SatinAlloy",high)
    beam("WindshieldWiper",(-.46,.966,-.846),(.30,.987,-.838),.009,
         "DarkComposite")
    # Steering wheel's toroid remains visible, though not yet driving-animated.
    ring("SteeringWheel",(-.398,.879,-.485),.121,.011,
         "DarkComposite",high)
    beam("SteeringColumn",(-.398,.865,-.487),(-.398,.842,-.600),
         .018,"SatinAlloy",high)
    # Soft top is physically stowed, without pretending an animated roof is implemented.
    box("FoldedSoftTopCassette",(0,.925,.83),(1.23,.14,.31),
        "SoftTopStowed",.055,high)
    for sign,name in ((-1,"L"),(1,"R")):
        for z,label in zip(AXLES,("F","R")):
            tire_and_brake("Wheel"+label+name,sign,z,high)
    for name,location in SOCKETS.items():
        socket(socket_prefix+name,location)


def cameras_and_preview(preview_col):
    global ACTIVE_COLLECTION
    ACTIVE_COLLECTION=preview_col
    ground=box("PreviewGround",(0,0,-.045),(200,200,.075),"DarkComposite",0)
    # Render preview includes high-resolution *source* but not game LODs.
    camera=bpy.data.cameras.new("PreviewCamera")
    cam=bpy.data.objects.new("PreviewCamera",camera)
    preview_col.objects.link(cam)
    bpy.context.scene.camera=cam
    scene=bpy.context.scene
    scene.render.engine="BLENDER_WORKBENCH"
    scene.render.resolution_x=1152
    scene.render.resolution_y=720
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format="PNG"
    scene.display.shading.light="STUDIO"
    scene.display.shading.color_type="MATERIAL"
    scene.display.shading.show_cavity=True
    scene.display.shading.cavity_type="BOTH"
    scene.display.shading.curvature_ridge_factor=1.2
    scene.render.film_transparent=False
    scene.camera.data.type="ORTHO"
    scene.camera.data.ortho_scale=6.6
    return cam


def render_views(camera, output_dir, prefix=''):
    shots={
        "front_three_quarter":((5.7,3.3,-6.2),(0,.69,0),6.6),
        "rear_three_quarter":((-5.7,3.1,6.2),(0,.69,0),6.6),
        "profile":((6.0,2.5,.05),(0,.68,0),6.6),
        "open_cockpit":((3.8,6.6,-2.1),(0,.68,0),6.6),
        # Fixed professional inspection closeups. These reveal whether the
        # authoring tool actually creates coherent detail rather than detail
        # that disappears at ordinary gallery viewing distances.
        "front_optic_macro":((2.6,1.8,-3.42),(.60,.81,-1.93),1.70),
        "front_wheel_macro":((2.55,1.17,-2.02),(.81,.37,-1.38),1.72),
        "fender_shoulder_macro":((2.25,2.15,-1.68),(.66,.85,-1.30),1.78),
    }
    for name,(eye,target,scale) in shots.items():
        # Preview cameras are specified in game coordinates, transformed to
        # Blender's native Z-up world used by the editable source file.
        camera.location=(eye[0],-eye[2],eye[1])
        target_blender=(target[0],-target[2],target[1])
        direction=Vector(target_blender)-camera.location
        camera.rotation_euler=direction.to_track_quat("-Z","Y").to_euler()
        camera.data.ortho_scale=scale
        bpy.context.scene.render.filepath=str(output_dir/(prefix+name+".png"))
        bpy.ops.render.render(write_still=True)


def pressed_panels(col):
    """Sweep the previously vertical ends around the wheels, retain every pivot."""
    bpy.context.view_layer.update()
    for obj in col.objects:
        if obj.type!="MESH" or obj.name.startswith(("Wheel","ArchInner","Underbody")):
            continue
        world=obj.matrix_world
        inv=world.inverted()
        for vertex in obj.data.vertices:
            x,y,z=world @ vertex.co
            def smooth(t):
                t=max(0,min(t,1))
                return t*t*(3-2*t)
            front=smooth((-z-1.83)/.36)
            rear=smooth((z-1.84)/.36)
            wrap=(x/.76)**2
            # The inner grille is already bowed and must return to the nose.
            z+=front*(.148*wrap+.18*(y-.44)**2)-rear*(.10*wrap+.08*(y-.49)**2)
            y-=front*.084*smooth((y-.52)/.28)*(1-.48*wrap)
            vertex.co=inv @ Vector((x,y,z))
        obj.data.update()


def rear_headrests(high):
    # Rolled fairings taper to a flush trailing edge behind the hoops.
    for s in (-1,1):
        verts=[];faces=[]
        length=30 if high else 12
        n=24 if high else 10
        for j in range(length+1):
            t=j/length
            z=.88+t*1.028
            width,_=width_shoulder(z)
            for i in range(n+1):
                u=2*i/n-1
                x=s*(.413+.016*t)+u*.278*(1-.44*t)
                y=body_surface_point(z,x/width)[1]
                y+=.158*(1-u*u)**2*(1-t)**2*(1+1.21*t)-.008
                verts.append((x,y,z))
                if i and j:
                    k=len(verts)-1
                    faces.append((k-n-2,k-1,k,k-n-1))
        add_manufactured_thickness(mesh("HoopFairing"+str(s),verts,faces,"VesperPetrolBlue"),high)


def batch_export_parts(col):
    # Join rigid, modifier-free runs only after the unjoined .blend is saved.
    for prefix in (["CopperSurround","Louver"]+
                   ["HeadLamp"+side+"_DRL" for side in ("Left","Right")]+
                   ["Wheel"+axle+side+"_Spoke" for axle in "FR" for side in "LR"]):
        group=[ob for ob in col.objects if ob.type=="MESH" and
               ob.name.startswith(prefix) and len(ob.modifiers)==0]
        if len(group)>1:
            bpy.ops.object.select_all(action='DESELECT')
            for ob in group:
                ob.select_set(True)
            bpy.context.view_layer.objects.active=group[0]
            bpy.ops.object.join()


def build(output_dir:Path,preview=True):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    global MATERIALS
    MATERIALS={name:material(name,*args,alpha=.22 if name=="Glazing" else 1.0)
               for name,args in PALETTE.items()}
    high=collection("MASTER__DETAIL__NONSHIPPING")
    low0=collection("GAME__LOD0")
    low1=collection("GAME__LOD1")
    build_geometry(high,True,'MASTER_')
    build_geometry(low0,False)
    # LOD1 begins with the same semantic parts and reduces complexity through
    # a decimation modifier for mesh-only components (do not modify socket empties).
    build_geometry(low1,False,'LOD1_')
    for col in (high,low0,low1):
        pressed_panels(col)
    # Require proper independent double-sided sheet geometry, not simply
    # accepting paper-thin body geometry because the render happens to look good.
    sheet_layers={}
    for layer in (high,low0,low1):
        manufactured=[
            (obj,mod) for obj in layer.objects if obj.type=="MESH"
            for mod in obj.modifiers if mod.type=="SOLIDIFY"]
        if len(manufactured)<10:
            raise RuntimeError("Missing manufactured thickness on core body panels: "+layer.name)
        minimum=min(abs(mod.thickness) for _,mod in manufactured)
        if minimum<.004:
            raise RuntimeError("Sheet metal thinner than 4mm in "+layer.name)
        sheet_layers[layer.name]={
            "closed_sheet_panel_count":len(manufactured),
            "minimum_sheet_thickness_mm":round(minimum*1000.,3)}
    # Authoring geometry and sockets use NightGrid (+Y up, -Z forward);
    # Blender uses native +Z up. Rotate +90deg about X BEFORE saving/export.
    # The Blender glTF exporter converts this native basis to glTF +Y up,
    # restoring the original NightGrid model coordinates on import.
    to_blender=Matrix.Rotation(math.pi/2,4,"X")
    for part_collection in (high, low0, low1):
        for obj in part_collection.objects:
            obj.matrix_world=to_blender @ obj.matrix_world
    for ob in low1.objects:
        if ob.type=="MESH" and len(ob.data.polygons)>90:
            mod=ob.modifiers.new("distant mesh reduction","DECIMATE")
            mod.ratio=.55
    output_dir.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(output_dir/"vesper_v2_master.blend"),compress=True)
    def export(selected_col,filename):
        batch_export_parts(selected_col)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in selected_col.objects:
            obj.select_set(True)
        meshes=[ob for ob in selected_col.objects if ob.type=="MESH"]
        if meshes:
            bpy.context.view_layer.objects.active=meshes[0]
        bpy.ops.export_scene.gltf(filepath=str(output_dir/filename),
            export_format="GLB",use_selection=True,export_apply=True,
            export_materials="EXPORT")
    export(low0,"vesper_v2_lod0.glb")
    # Blender enforces globally unique object names. Export each independent
    # LOD with the *same exact Godot socket contract*, never suffixed .001.
    for socket_name in SOCKETS:
        low0.objects["" + socket_name].name="LOD0_"+socket_name
        low1.objects["LOD1_"+socket_name].name=socket_name
    export(low1,"vesper_v2_lod1.glb")
    if preview:
        preview_col=collection("OFFLINE_PREVIEW_ONLY")
        camera=cameras_and_preview(preview_col)
        low0.hide_render=True
        low1.hide_render=True
        high.hide_render=False
        render_views(camera,output_dir)
    manifest={
        "id":"nightgrid.vesper_v2.original_roadster",
        "status":"cascadia_playtest_roof_stowed",
        "source":"tools/vehicles/author_vesper_v2_blender.py",
        "blender":bpy.app.version_string,
        "unit":"metre","up":"+Y","forward":"-Z",
        "dimensions":{"length_m":LENGTH,"width_m":WIDTH,
                      "wheelbase_m":WHEELBASE},
        "seat_count":2,"roof":"stowed_prototype_only",
        "manufactured_sheet_panels":sheet_layers,
        "sockets":list(SOCKETS),
        "files":{},
        "evidence":"PNG files are offline Blender Workbench previews, NOT gameplay",
        "licence":"all authored meshes original to NightGrid; no outside car assets",
    }
    for file in output_dir.iterdir():
        if file.is_file() and file.name!="source.json":
            manifest["files"][file.name]={
                "sha256":hashlib.sha256(file.read_bytes()).hexdigest(),
                "bytes":file.stat().st_size,
            }
    (output_dir/"source.json").write_text(
        json.dumps(manifest,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    return manifest


def main():
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir",required=True,type=Path)
    parser.add_argument("--skip-preview",action="store_true")
    opts=parser.parse_args(args)
    print(json.dumps(build(opts.output_dir,not opts.skip_preview),indent=2))


if __name__=="__main__":
    main()
