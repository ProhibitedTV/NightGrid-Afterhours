"""Dimensioned architectural finish for the retained campus, not a new shell.

All coordinates derive from the accepted annex wall/opening contract.
Decorative finishes sit on the wall face, outside the clear door aperture.
Godot primitive UV2 is generated at scene import; native validation is required.
"""
import hashlib
import json
from pathlib import Path
from synaxis_retained_campus import WALL_EDGES, ROOM_HEADERS, PORTAL, PORTAL_HEIGHT, REAR_EXIT, REAR_EXIT_HEIGHT, PODIUM

FINISH = "scenes/synaxis/campus_architectural_finish.tscn"
MATERIALS = {
    "Frame": ((.26,.30,.31), .42,.65),
    "Skirting": ((.14,.16,.17), .68,.12),
    "Threshold": ((.32,.35,.36), .48,.65),
    "Rail": ((.22,.26,.27), .58,.30),
}

def openings():
    # axis along the opening, centre of wall, clear width, clear height, thickness.
    for x,z in ROOM_HEADERS:
        yield ("x",x,z,2.0,2.50,.16)
    yield ("z",17.0,20.5,2.0,2.50,.16)
    yield ("z",8.5,sum(PORTAL)/2,PORTAL[1]-PORTAL[0],PORTAL_HEIGHT,.25)
    yield ("x",sum(REAR_EXIT)/2,PODIUM[3],REAR_EXIT[1]-REAR_EXIT[0],REAR_EXIT_HEIGHT,.16)

def boxes():
    rows=[]
    def add(name, center, size, material):
        rows.append({"name":name,"center":[round(v,6) for v in center],"size":[round(v,6) for v in size],"material":material})
    for i,(axis,x,z,width,height,wall) in enumerate(openings()):
        # Both faces of the casing are mounted on solid wall, not inside
        # the clear opening. No collider or door leaf is added.
        for face in (-1,1):
            for side in (-1,1):
                along=side*(width/2+.045)
                cross=face*(wall/2+.012)
                center=(x+along,height/2,z+cross) if axis=="x" else (x+cross,height/2,z+along)
                size=(.09,height,.024) if axis=="x" else (.024,height,.09)
                add(f"Portal{i}Face{face+1}Jamb{side+1}",center,size,"Frame")
            center=(x,height+.045,z+face*(wall/2+.012)) if axis=="x" else (x+face*(wall/2+.012),height+.045,z)
            size=(width+.18,.09,.024) if axis=="x" else (.024,.09,width+.18)
            add(f"Portal{i}Face{face+1}Header",center,size,"Frame")
        add(f"Portal{i}Threshold",(x,.004,z),(width,.008,wall+.04) if axis=="x" else (wall+.04,.008,width),"Threshold")
    x0,z0,x1,z1=PODIUM
    for i,(a,b) in enumerate(WALL_EDGES):
        ax,az=a; bx,bz=b
        horizontal=az==bz
        length=abs(bx-ax) if horizontal else abs(bz-az)
        if length<=.24:
            continue
        x,z=(ax+bx)/2,(az+bz)/2
        faces=(-1,1)
        # Only interior faces on the exposed perimeter.
        if horizontal and z==z0: faces=(1,)
        elif horizontal and z==z1: faces=(-1,)
        elif not horizontal and x==x0: faces=(1,)
        elif not horizontal and x==x1: faces=(-1,)
        for face in faces:
            center=(x,.075,z+face*.091) if horizontal else (x+face*.091,.075,z)
            size=(length-.20,.15,.022) if horizontal else (.022,.15,length-.20)
            add(f"Skirting{i}Face{face+1}",center,size,"Skirting")
    # Durable wall protection on the two long central service-corridor
    # faces; stop before openings and the rear turnaround.
    for i,(x,z,length) in enumerate(((14.091,14.625,15.75),(16.909,12.875,12.75))):
        add(f"ServiceRail{i}",(x,.92,z),(.022,.10,length),"Rail")
    if len(rows)!=len({r["name"] for r in rows}):
        raise ValueError("Duplicate finish receiver")
    return rows

def render_scene(rows):
    def vec(values): return ", ".join(str(v) for v in values)
    lines=['[gd_scene format=3]','']
    for label,(rgb,rough,metal) in MATERIALS.items():
        lines += [f'[sub_resource type="StandardMaterial3D" id="{label}"]',
                  f'albedo_color = Color({vec(rgb)}, 1)',f'roughness = {rough}',f'metallic = {metal}','']
    for row in rows:
        lines += [f'[sub_resource type="BoxMesh" id="Mesh_{row["name"]}"]',
                  f'size = Vector3({vec(row["size"])})','add_uv2 = true','uv2_padding = 2.0','']
    lines += ['[node name="CampusArchitecturalFinish" type="Node3D"]','']
    for row in rows:
        lines += [f'[node name="{row["name"]}" type="MeshInstance3D" parent="."]',
                  f'position = Vector3({vec(row["center"])})',
                  f'mesh = SubResource("Mesh_{row["name"]}")',
                  f'material_override = SubResource("{row["material"]}")','gi_mode = 1','']
    return "\n".join(lines)+"\n"

def stage_finish(out, source, hashes):
    rows=boxes()
    path=out/FINISH
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(render_scene(rows),encoding="utf-8")
    hashes[FINISH]=hashlib.sha256(path.read_bytes()).hexdigest()
    i=source.index("[sub_resource")
    source=source[:i]+f'[ext_resource type="PackedScene" path="res://{FINISH}" id="CampusFinish"]\n\n'+source[i:]
    i=source.index('[node name="Indirect"')
    source=source[:i]+'[node name="CampusArchitecturalFinish" parent="." instance=ExtResource("CampusFinish")]\n\n'+source[i:]
    return source, rows
