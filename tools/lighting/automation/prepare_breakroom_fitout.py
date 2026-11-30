"""Stage real static breakroom art, using the runtime's authored material recipe."""
import json
import re
import shutil
import struct
from pathlib import Path

ROOM = "assets/models/nightgrid/synaxis_breakroom/breakroom.glb"
RUNTIME = "scripts/synaxis_breakroom.gd"
PLACEMENT = "scripts/synaxis_campus_review.gd"
BASES = {
    "SCANS": "assets/pbr/synaxis_breakroom/",
    "METAL": "assets/models/nightgrid/central_exchange_storefront/textures/",
    "AGGREGATE": "assets/models/nightgrid/central_exchange_curb/textures/",
}

def copy_dependency(root, out, rel, hashes):
    from hashlib import sha256
    src = root/rel
    dst = out/rel
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, dst)
    hashes[rel] = sha256(dst.read_bytes()).hexdigest()

def color(value):
    if value == "WHITE":
        return "Color(1, 1, 1, 1)"
    return "Color(" + ", ".join(str(int(value[i:i+2],16)/255) for i in (0,2,4)) + ", 1)"

def stage_fitout(root, out, source, hashes):
    # Read the shipped recipe and actual GLB, never regenerate or resize art.
    runtime = (root/RUNTIME).read_text(encoding="utf-8")
    placement = (root/PLACEMENT).read_text(encoding="utf-8")
    if "BREAKROOM_ART_ORIGIN = Vector3(20.015,0,27.45)" not in placement:
        raise ValueError("Runtime room transform changed")
    for name, path in BASES.items():
        if f'const {name} = "res://{path}"' not in runtime:
            raise ValueError("Runtime texture path changed")
    regex = r'"(\w+)": \[(\w+) \+ "([^"]+)", \w+ \+ "([^"]+)", \w+ \+ "([^"]+)", Color(?:\("([0-9a-f]+)"\)|\.(WHITE)), ([\d.]+), ([\d.]+)\]'
    maps = re.findall(regex,runtime)
    if {m[0] for m in maps} != {"Terrazzo","Walnut","Tile","Steel","Counter"}:
        raise ValueError("Runtime material recipe changed")
    copy_dependency(root,out,ROOM,hashes)
    preset = (root/(ROOM+".import")).read_text(encoding="utf-8")
    preset = re.sub(r'^(uid|path|dest_files)=.*\n','',preset,flags=re.M)
    preset = re.sub(r'^meshes/light_baking=.*$', 'meshes/light_baking=2',preset,flags=re.M)
    preset = re.sub(r'^meshes/lightmap_texel_size=.*$', 'meshes/lightmap_texel_size=0.05',preset,flags=re.M)
    (out/(ROOM+".import")).write_text(preset,encoding="utf-8")
    from hashlib import sha256
    hashes[ROOM+".import"] = sha256((out/(ROOM+".import")).read_bytes()).hexdigest()
    for rel in (RUNTIME,PLACEMENT):
        hashes[rel] = sha256((root/rel).read_bytes()).hexdigest()
    raw=(root/ROOM).read_bytes()
    gltf=json.loads(raw[20:20+struct.unpack_from("<I",raw,12)[0]])
    nodes=gltf["nodes"]
    roots=gltf["scenes"][gltf.get("scene",0)]["nodes"]
    if len(roots)==1 and "mesh" not in nodes[roots[0]]:
        roots=nodes[roots[0]].get("children",[])
    if not roots or any("mesh" not in nodes[n] or nodes[n].get("children") for n in roots):
        raise ValueError("Expected flat authored room mesh hierarchy")
    ext=f'[ext_resource type="PackedScene" path="res://{ROOM}" id="FitoutRoom"]\n'
    subs=""
    labels={"Diffuser"}
    for label,base,a,n,arm,hexcolor,white,metal,normal in maps:
        ids=[]
        for suffix,filename in zip(("Color","Normal","ARM"),(a,n,arm)):
            rel=BASES[base]+filename
            if rel not in hashes:
                copy_dependency(root,out,rel,hashes)
                if (root/(rel+".import")).is_file():
                    copy_dependency(root,out,rel+".import",hashes)
            id=f"Fitout{label}{suffix}"
            ext+=f'[ext_resource type="Texture2D" path="res://{rel}" id="{id}"]\n'
            ids.append(id)
        albedo,norm,orm=ids
        subs+=f'''[sub_resource type="StandardMaterial3D" id="Fitout{label}"]
resource_name = "{label}"
albedo_color = {color(hexcolor or white)}
albedo_texture = ExtResource("{albedo}")
normal_enabled = true
normal_texture = ExtResource("{norm}")
normal_scale = {normal}
roughness_texture = ExtResource("{orm}")
roughness_texture_channel = 1
ao_enabled = true
ao_texture = ExtResource("{orm}")
ao_texture_channel = 0
metallic = {metal}
texture_filter = 5

'''
        labels.add(label)
    if 'mat.emission_energy_multiplier = 1.05' not in runtime:
        raise ValueError("Runtime diffuser recipe changed")
    subs+=f'''[sub_resource type="StandardMaterial3D" id="FitoutDiffuser"]
resource_name = "Diffuser"
albedo_color = {color("d6e2dc")}
roughness = 0.48
emission_enabled = true
emission = {color("e0eee7")}
emission_energy_multiplier = 1.05

'''
    i=source.index("[sub_resource")
    source=source[:i]+ext+"\n"+subs+source[i:]
    block='[node name="BreakroomFitout" parent="." instance=ExtResource("FitoutRoom")]\ntransform = Transform3D(-1, 0, 0, 0, 1, 0, 0, 0, -1, 20.015, 0, 27.45)\n\n'
    inventory={}
    for index,n in enumerate(roots):
        node=nodes[n]
        name=node["name"]
        if not re.fullmatch(r"[A-Za-z0-9_]+",name) or name in inventory:
            raise ValueError("Unexpected authored node name "+name)
        slots=[gltf["materials"][prim["material"]]["name"] for prim in gltf["meshes"][node["mesh"]]["primitives"]]
        overrides={str(i): label for i,label in enumerate(slots) if label in labels}
        inventory[name]=overrides
        if overrides:
            block+=f'[node name="{name}" parent="BreakroomFitout" index="{index}"]\n'
            for slot,label in overrides.items():
                block+=f'surface_material_override/{slot} = SubResource("Fitout{label}")\n'
            block+="\n"
    if not {"Floor","Table","CeilingGrid","Luminaires","Casework"} <= inventory.keys() or "Diffuser" not in inventory["Luminaires"].values():
        raise ValueError("Missing authored room geometry or diffuser")
    i=source.index('[node name="Indirect"')
    source=source[:i]+block+source[i:]+'\n[editable path="BreakroomFitout"]\n'
    return source, inventory
