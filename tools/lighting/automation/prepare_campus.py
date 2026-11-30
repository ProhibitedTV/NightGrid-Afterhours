"""Stage the retained-campus indirect shell in an isolated editor project.

This stages inputs only. Do not promote its atlas or call it accepted without
a native bake, receiver/probe validation and matched render comparisons.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import sys

from prepare_pilot import ROOT, prepare
from prepare_breakroom_fitout import stage_fitout
sys.path.insert(0, str(ROOT / "tools/asset_refinement"))
from synaxis_retained_campus import PODIUM, annex_boxes, east_wall_boxes
from prepare_campus_finish import stage_finish
from prepare_campus_furnishings import stage_furnishings

SHELL = "assets/models/nightgrid/synaxis_architecture/ground_envelope.glb"
SCENE = "scenes/synaxis/ground_envelope.tscn"
CANDIDATE = SHELL.replace(".glb", "_campus_candidate.glb")
# Native baseline 6614451-22089 rejected four witnesses. Keep the
# original fixture grid and probes fixed; change only local emitter coverage.
TARGETED_FIXTURES = [
    (0.0, 3.294, -6.85),   # Security, south of the vestibule header
    (0.0, 3.294, 4.85),    # Lift landing
    (6.55, 3.294, 8.55),   # Reception return
    (21.0, 3.294, 20.5),   # Breakroom west half
    (25.0, 3.294, 20.5),   # Breakroom east half
]
# Keep the successful security/return and east breakroom fixture fixed.
# Move only two emitters toward the camera-facing lower hemisphere's
# surrounding floor area. No probe movement or emission boost.
OFFSET_FIXTURES = TARGETED_FIXTURES.copy()
OFFSET_FIXTURES[1] = (0.0, 3.294, 6.75)
OFFSET_FIXTURES[3] = (21.0, 3.294, 21.95)
EXPERIMENTS = {
    "baseline": [],
    "targeted-fixtures": TARGETED_FIXTURES,
    "offset-fixtures": OFFSET_FIXTURES,
    "breakroom-fitout": OFFSET_FIXTURES[:-1],
    "architectural-fitout": OFFSET_FIXTURES[:-1],
    "architectural-lit": OFFSET_FIXTURES[:-1] + [(23.75,3.294,-2.6),(22.5,3.294,16.0)],
    "architectural-furnished": OFFSET_FIXTURES[:-1] + [(23.75,3.294,-2.6),(22.5,3.294,16.0)],
}
PROBES = {
    "Conference": (13.75,1.48,-2.6),
    "Training": (23.75,1.48,-2.6),
    "CrossAisle": (18.3,1.48,4.75),
    "WestServices": (11.2,1.48,15.0),
    "EastServices": (22.5,1.48,14.3),
    "SouthSpine": (15.5,1.48,21.1),
    "Breakroom": (21.0,1.48,20.5),
}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def validated_candidate(directory):
    directory = directory.resolve()
    if directory == ROOT or ROOT in directory.parents or directory in ROOT.parents:
        raise ValueError("Candidate must be outside checkout")
    model = directory / Path(CANDIDATE).name
    manifest = directory / "campus_layout.json"
    if any(not p.is_file() or p.is_symlink() for p in (model, manifest)):
        raise ValueError("Missing scratch campus model/manifest")
    data = json.loads(manifest.read_text(encoding="utf-8"))
    expected = json.loads(json.dumps({
        "mode":"candidate-not-production","requires_rebake":True,
        "recovered_from":"467c34ace01cfac0020f968dbd3753d7c872eb87",
        "podium":PODIUM, "annex_boxes":annex_boxes(),
        "east_wall_boxes":east_wall_boxes(True)
    }))
    for key, value in expected.items():
        if data.get(key) != value:
            raise ValueError("Campus datum mismatch: " + key)
    if data.get("shell_sha256") != digest(model):
        raise ValueError("Campus digest mismatch")
    return model, manifest


def fixture_datums(text):
    # Read the actual committed gameplay layout instead of maintaining a
    # second set of fixture centres in the bake generator.
    centers = re.search(r"const CENTERS = \[(.*?)\]", text, re.S)
    rotated = re.search(r"const ROTATED = \[(.*?)\]", text, re.S)
    if centers is None or rotated is None:
        raise ValueError("Runtime lighting datum changed")
    poses = [tuple(float(x) for x in group) for group in
             re.findall(r"Vector3\(([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\)", centers[1])]
    turns = {int(x) for x in rotated[1].split(",")}
    if len(poses) != 15 or not turns <= set(range(len(poses))) or any(y != 3.294 for _,y,_ in poses):
        raise ValueError("Unexpected runtime fixture inventory")
    return poses, turns


def campus_scene(source, poses, turns):
    line, = [line for line in source.splitlines() if 'path="res://'+SHELL+'"' in line]
    source = source.replace(line, re.sub(r' uid="[^"]+"', '', line.replace(SHELL,CANDIDATE)))
    source = re.sub(r'^\[gd_scene[^\n]*\]', '[gd_scene format=3]', source, count=1, flags=re.M)
    # Match the landed stone response, rather than rebake outdoor aggregate.
    start = source.index('[sub_resource type="StandardMaterial3D" id="Aggregate"]')
    end = source.index('[sub_resource',start+1)
    source = source[:start] + """[sub_resource type="StandardMaterial3D" id="Aggregate"]
albedo_color = Color(0.74902, 0.76078, 0.74118, 1)
albedo_texture = ExtResource("8")
roughness_texture = ExtResource("10")
roughness_texture_channel = 1
normal_enabled = true
normal_scale = 0.075
normal_texture = ExtResource("9")
uv1_scale = Vector3(0.65, 0.65, 0.65)
uv1_triplanar = true

""" + source[end:]
    start = source.index('[node name="ReceptionLuminaire"')
    end = source.index('[node name="Indirect"',start)
    fixture = re.sub(r' unique_id=\d+', '', source[start:end])
    if fixture.count('parent="ReceptionLuminaire"') != 5:
        raise ValueError("Original authored fixture changed")
    extra = ""
    for index, (x,y,z) in enumerate(poses):
        name = f"CampusLuminaire{index:02d}"
        basis = "0, 0, -1, 0, 1, 0, 1, 0, 0" if index in turns else "1, 0, 0, 0, 1, 0, 0, 0, 1"
        extra += fixture.replace("ReceptionLuminaire",name).replace(
            "1, 0, 0, 0, 1, 0, 0, 0, 1, 3.7, 3.294, 7.5",f"{basis}, {x}, {y}, {z}")
    if extra.count('transform = Transform3D(') != len(poses):
        raise ValueError("Fixture staging failed")
    receivers = '''[node name="CampusFloor" parent="Shell"]
material_override = SubResource("Aggregate")
cast_shadow = 0

[node name="CampusCeiling" parent="Shell"]
material_override = SubResource("CeilingPaint")

[node name="CampusWalls" parent="Shell"]
material_override = SubResource("Plaster")

'''
    # Imported inherited overrides need index, matching the generator's
    # actual node order; set below from the candidate GLB metadata.
    source = source[:start] + receivers + source[start:end] + extra + source[end:]
    probe_block = "".join(f'\n[node name="{key}" type="LightmapProbe" parent="Indirect"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, {y}, {z})\n' for key,(x,y,z) in PROBES.items())
    source = source.replace('[editable path="Shell"]',probe_block+'\n[editable path="Shell"]')
    source += "".join(f'\n[editable path="CampusLuminaire{i:02d}"]\n' for i in range(len(poses)))
    return source


def stage(out, candidate, experiment="baseline", godot=None):
    if experiment not in EXPERIMENTS:
        raise ValueError("Unknown campus experiment")
    model, manifest = validated_candidate(candidate)
    layout = ROOT/"scripts/synaxis_campus_lighting.gd"
    poses, turns = fixture_datums(layout.read_text(encoding="utf-8"))
    extra_poses = EXPERIMENTS[experiment]
    poses = poses + extra_poses
    # Existing isolated automation copies the exact tracked PBR and fixture
    # dependencies, removes old light_data, and sets up the native plugin.
    prepare(out, "synaxis-ground")
    source_path = out/SCENE
    source = campus_scene(source_path.read_text(encoding="utf-8"), poses, turns)
    # The candidate retains the original six mesh names, but their order
    # can shift. Derive inherited child indices from actual GLB scene roots.
    import struct
    raw = model.read_bytes()
    size = struct.unpack_from("<I",raw,12)[0]
    gltf = json.loads(raw[20:20+size])
    roots = gltf["scenes"][gltf.get("scene",0)]["nodes"]
    if len(roots)==1 and "mesh" not in gltf["nodes"][roots[0]]:
        roots=gltf["nodes"][roots[0]].get("children",[])
    indices={gltf["nodes"][node]["name"]:i for i,node in enumerate(roots)}
    names=("Floor","Ceiling","Walls","Practicals","ReceptionStone","ReceptionTrim","CampusFloor","CampusCeiling","CampusWalls")
    if not set(names)<=indices.keys():
        raise ValueError("Unexpected candidate GLB mesh hierarchy")
    for name in names:
        pattern = rf'(\[node name="{name}" parent="Shell")(?: index="\d+")?'
        source, count = re.subn(pattern,rf'\g<1> index="{indices[name]}"',source)
        if count != 1:
            raise ValueError("Missing receiver "+name)
    source_path.write_text(source,encoding="utf-8")
    dest=out/CANDIDATE
    shutil.copy2(model,dest)
    preset=(ROOT/(SHELL+".import")).read_text(encoding="utf-8")
    preset=re.sub(r'^(uid|path|dest_files)=.*\n','',preset,flags=re.M)
    preset=re.sub(r'^source_file=.*$',f'source_file="res://{CANDIDATE}"',preset,flags=re.M)
    (out/(CANDIDATE+".import")).write_text(preset,encoding="utf-8")
    shutil.copy2(manifest,out/"campus_layout.json")
    validator = "tools/lighting/validate_synaxis_campus.gd"
    shutil.copy2(ROOT/validator,out/validator)
    capture = "tools/lighting/capture_synaxis_campus.gd"
    shutil.copy2(ROOT/capture,out/capture)
    inputs_path=out/"inputs.json"
    inputs=json.loads(inputs_path.read_text(encoding="utf-8"))
    fitout = {}
    finish = []
    furniture = {}
    if experiment in ("breakroom-fitout","architectural-fitout","architectural-lit","architectural-furnished"):
        source, fitout = stage_fitout(ROOT, out, source, inputs["dependencies"])
    if experiment.startswith("architectural-"):
        source, finish = stage_finish(out, source, inputs["dependencies"])
    if experiment == "architectural-furnished":
        source, furniture = stage_furnishings(ROOT, out, source, inputs["dependencies"], godot)
    source_path.write_text(source, encoding="utf-8")
    inputs.update(profile="synaxis-campus", receivers=9+5*(len(poses)+1)+len(fitout)+len(finish)+len(furniture), probes=14,
                  fitout_inventory=fitout, finish_inventory=finish, furniture_inventory=furniture,
                  experiment=experiment, campus_fixture_count=len(poses),
                  experiment_settings={"additional_fixture_centers_m": extra_poses},
                  campus_shell_sha256=digest(model),
                  fixture_layout_sha256=digest(layout),
                  unbaked_scene_sha256=digest(source_path),
                  scope="shell, breakroom, architectural finish, annex and core furnishings, public security counter; native acceptance pending" if furniture else ("shell, breakroom and architectural finish; native acceptance pending" if finish else ("shell and authored breakroom fitout; native acceptance pending" if fitout else "fixed shell and recessed fixtures only; native acceptance pending")))
    inputs["dependencies"][validator]=digest(out/validator)
    inputs["dependencies"][capture]=digest(out/capture)
    inputs["dependencies"][CANDIDATE+".import"]=digest(out/(CANDIDATE+".import"))
    inputs["dependencies"][CANDIDATE]=digest(dest)
    inputs["dependencies"]["campus_layout.json"]=digest(out/"campus_layout.json")
    inputs_path.write_text(json.dumps(inputs,indent=2)+"\n",encoding="utf-8")
    print("CAMPUS_BAKE_INPUTS STAGED:", out)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--campus",type=Path,required=True)
    parser.add_argument("--experiment",choices=EXPERIMENTS,default="baseline")
    parser.add_argument("--godot",type=Path,help="Required only for architectural-furnished")
    args=parser.parse_args()
    stage(args.out.resolve(),args.campus,args.experiment,args.godot)
