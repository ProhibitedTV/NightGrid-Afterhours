"""Stage tracked lighting inputs in a fresh, isolated Godot editor project."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil

ROOT=Path(__file__).resolve().parents[3]
VALIDATOR="tools/lighting/validate_synaxis_reception.gd"
CAPTURE="tools/lighting/capture_synaxis_reception_bake.gd"
PROFILES={
    "reception": ("tools/lighting/synaxis_reception_bake.tscn", "ReceptionGI", 11, 3),
    "synaxis-ground": ("scenes/synaxis/ground_envelope.tscn", "Indirect", 11, 7),
}

# Scratch-only one-factor experiments. Godot 4.7 defaults: subdivision 8,
# three bounces, bounce energy 1.0. Keep authored witness positions intact.
EXPERIMENTS={"baseline": {}, "probe16": {"generate_probes_subdiv": 3},
             "bounce6": {"bounces": 6},
             "return-fixture": {"fixture_center_m": [6.5, 3.294, 8.65], "additional_receivers": 5}}
def experimental_source(source, profile, experiment):
    settings=EXPERIMENTS[experiment]
    if experiment=="baseline":
        return source
    if profile!="synaxis-ground":
        raise ValueError("Experiments are ground-floor only")
    if experiment=="return-fixture":
        return add_return_fixture(source,settings["fixture_center_m"])
    anchor='[node name="Indirect" type="LightmapGI"'
    lines=source.splitlines(keepends=True)
    matches=[i for i,line in enumerate(lines) if line.startswith(anchor)]
    if len(matches)!=1:
        raise ValueError("Expected exactly one ground-floor LightmapGI")
    i=matches[0]+1
    end=next((j for j in range(i,len(lines)) if lines[j].startswith("[")),len(lines))
    for key,value in settings.items():
        if any(line.startswith(key+" = ") for line in lines[i:end]):
            raise ValueError("Ground-floor experiment baseline changed: "+key)
    lines[i:i]=[f"{key} = {value}\n" for key,value in settings.items()]
    return "".join(lines)

def add_return_fixture(source, center):
    # Copy exactly the existing authored luminaire and its child overrides.
    # Its 3.29m width fits between x=4.855 and 8.145, inside the east wall.
    # A different z row keeps it separate from the existing reception fixture.
    anchor='[node name="ReceptionLuminaire" parent="."'
    stop='[node name="Indirect" type="LightmapGI"'
    if source.count(anchor)!=1 or source.count(stop)!=1 or "ReturnTrialLuminaire" in source:
        raise ValueError("Fixture trial baseline changed")
    start=source.index(anchor)
    end=source.index(stop)
    if end<=start:
        raise ValueError("Unexpected fixture node order")
    block=source[start:end]
    if len(re.findall(r'^\[node ',block,re.M))!=6:
        raise ValueError("Expected one fixture root and five receivers")
    if block.count("transform = Transform3D(")!=1 or block.count('material_override = SubResource("Diffuser")')!=1:
        raise ValueError("Fixture transform or emission override changed")
    block=re.sub(r' unique_id=\d+', '',block).replace("ReceptionLuminaire","ReturnTrialLuminaire")
    block=re.sub(r'^transform = Transform3D\([^\n]+\)
    out=out.resolve()
    if out==ROOT or ROOT in out.parents or out in ROOT.parents or out.exists():
        raise ValueError("Use a new scratch directory outside checkout")
    scene_path, node_path, receivers, probes = PROFILES[profile]
    source=(ROOT/scene_path).read_text(encoding="utf-8")
    paths=re.findall(r'path="res://([^"]+)"',source)
    if not paths or not any(x.endswith(".lmbake") for x in paths):
        raise ValueError("Pilot scene dependencies changed")
    source=re.sub(r'^\[ext_resource type="LightmapGIData"[^\n]*\]\n','',source,flags=re.M)
    source=re.sub(r'^light_data = ExtResource\("[^"]+"\)\n','',source,flags=re.M)
    source=experimental_source(source,profile,experiment)
    receivers+=EXPERIMENTS[experiment].get("additional_receivers",0)
    out.mkdir(parents=True)
    hashes={}
    for relative in [*paths,VALIDATOR,CAPTURE]:
        if relative.endswith(".lmbake"): continue
        src=ROOT/relative
        if not src.is_file() or ROOT not in src.resolve().parents:
            raise ValueError("Missing or unsafe dependency "+relative)
        for p in (src,src.with_name(src.name+".import")):
            if p.is_file():
                rel=p.relative_to(ROOT)
                dest=out/rel; dest.parent.mkdir(parents=True,exist_ok=True)
                shutil.copy2(p,dest); hashes[str(rel)]=hashlib.sha256(p.read_bytes()).hexdigest()
    scene=out/scene_path; scene.parent.mkdir(parents=True,exist_ok=True)
    scene.write_text(source,encoding="utf-8")
    plugin=out/"addons/nightgrid_bake"; plugin.mkdir(parents=True)
    shutil.copy2(Path(__file__).with_name("pilot_plugin.gd.txt"),plugin/"pilot_plugin.gd")
    (plugin/"plugin.cfg").write_text('[plugin]\nname="NightGrid Bake Pilot"\ndescription="Isolated editor lightmap automation"\nauthor="BitRiver"\nversion="1.0"\nscript="pilot_plugin.gd"\n',encoding="utf-8")
    (out/"project.godot").write_text('config_version=5\n[application]\nconfig/name="NightGrid Isolated Bake Pilot"\n[editor_plugins]\nenabled=PackedStringArray("res://addons/nightgrid_bake/plugin.cfg")\n[rendering]\nrenderer/rendering_method="forward_plus"\n',encoding="utf-8")
    (out/"nightgrid_bake_pilot.marker").write_text("isolated candidate\n",encoding="utf-8")
    (out/"inputs.json").write_text(json.dumps({
        "profile": profile, "scene": scene_path, "gi_node": node_path,
        "experiment": experiment, "experiment_settings": EXPERIMENTS[experiment],
        "receivers": receivers, "probes": probes,
        "scene_sha256": hashlib.sha256((ROOT/scene_path).read_bytes()).hexdigest(),
        "dependencies": hashes,
        "unbaked_scene_sha256": hashlib.sha256(scene.read_bytes()).hexdigest(),
    },indent=2)+"\n",encoding="utf-8")
    print(out)

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out",type=Path,required=True)
    p.add_argument("--profile", choices=PROFILES, default="reception")
    p.add_argument("--experiment",choices=EXPERIMENTS,default="baseline")
    args = p.parse_args()
    prepare(args.out, args.profile, args.experiment)
,
        "transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, "+", ".join(map(str,center))+")",block,flags=re.M)
    editable='[editable path="ReceptionLuminaire"]'
    if source.count(editable)!=1:
        raise ValueError("Fixture editability changed")
    return (source[:end]+block+source[end:]).replace(editable,editable+'\n[editable path="ReturnTrialLuminaire"]')

def prepare(out, profile="reception", experiment="baseline"):
    out=out.resolve()
    if out==ROOT or ROOT in out.parents or out in ROOT.parents or out.exists():
        raise ValueError("Use a new scratch directory outside checkout")
    scene_path, node_path, receivers, probes = PROFILES[profile]
    source=(ROOT/scene_path).read_text(encoding="utf-8")
    paths=re.findall(r'path="res://([^"]+)"',source)
    if not paths or not any(x.endswith(".lmbake") for x in paths):
        raise ValueError("Pilot scene dependencies changed")
    source=re.sub(r'^\[ext_resource type="LightmapGIData"[^\n]*\]\n','',source,flags=re.M)
    source=re.sub(r'^light_data = ExtResource\("[^"]+"\)\n','',source,flags=re.M)
    source=experimental_source(source,profile,experiment)
    out.mkdir(parents=True)
    hashes={}
    for relative in [*paths,VALIDATOR,CAPTURE]:
        if relative.endswith(".lmbake"): continue
        src=ROOT/relative
        if not src.is_file() or ROOT not in src.resolve().parents:
            raise ValueError("Missing or unsafe dependency "+relative)
        for p in (src,src.with_name(src.name+".import")):
            if p.is_file():
                rel=p.relative_to(ROOT)
                dest=out/rel; dest.parent.mkdir(parents=True,exist_ok=True)
                shutil.copy2(p,dest); hashes[str(rel)]=hashlib.sha256(p.read_bytes()).hexdigest()
    scene=out/scene_path; scene.parent.mkdir(parents=True,exist_ok=True)
    scene.write_text(source,encoding="utf-8")
    plugin=out/"addons/nightgrid_bake"; plugin.mkdir(parents=True)
    shutil.copy2(Path(__file__).with_name("pilot_plugin.gd.txt"),plugin/"pilot_plugin.gd")
    (plugin/"plugin.cfg").write_text('[plugin]\nname="NightGrid Bake Pilot"\ndescription="Isolated editor lightmap automation"\nauthor="BitRiver"\nversion="1.0"\nscript="pilot_plugin.gd"\n',encoding="utf-8")
    (out/"project.godot").write_text('config_version=5\n[application]\nconfig/name="NightGrid Isolated Bake Pilot"\n[editor_plugins]\nenabled=PackedStringArray("res://addons/nightgrid_bake/plugin.cfg")\n[rendering]\nrenderer/rendering_method="forward_plus"\n',encoding="utf-8")
    (out/"nightgrid_bake_pilot.marker").write_text("isolated candidate\n",encoding="utf-8")
    (out/"inputs.json").write_text(json.dumps({
        "profile": profile, "scene": scene_path, "gi_node": node_path,
        "experiment": experiment, "experiment_settings": EXPERIMENTS[experiment],
        "receivers": receivers, "probes": probes,
        "scene_sha256": hashlib.sha256((ROOT/scene_path).read_bytes()).hexdigest(),
        "dependencies": hashes,
        "unbaked_scene_sha256": hashlib.sha256(scene.read_bytes()).hexdigest(),
    },indent=2)+"\n",encoding="utf-8")
    print(out)

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out",type=Path,required=True)
    p.add_argument("--profile", choices=PROFILES, default="reception")
    p.add_argument("--experiment",choices=EXPERIMENTS,default="baseline")
    args = p.parse_args()
    prepare(args.out, args.profile, args.experiment)
