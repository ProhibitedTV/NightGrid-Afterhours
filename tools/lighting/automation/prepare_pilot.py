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

def add_return_fixture(source):
    """Duplicate the authored emissive fixture only in the isolated candidate."""
    start = source.index('[node name="ReceptionLuminaire"')
    end = source.index('[node name="Indirect"', start)
    fixture = source[start:end]
    if fixture.count('3.7, 3.294, 7.5)') != 1 or fixture.count('parent="ReceptionLuminaire"') != 5:
        raise ValueError("Reception fixture source changed; review the experiment")
    fixture = re.sub(r' unique_id=\d+', '', fixture)
    fixture = fixture.replace("ReceptionLuminaire", "ReturnLuminaire").replace(
        "3.7, 3.294, 7.5)", "6.55, 3.294, 8.55)")
    if 'ReturnLuminaire' in source:
        raise ValueError("Return fixture already present")
    return source[:end] + fixture + source[end:] + '\n[editable path="ReturnLuminaire"]\n'


def prepare(out, profile="reception", return_fixture=False):
    if return_fixture and profile != "synaxis-ground":
        raise ValueError("Return fixture requires synaxis-ground")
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
    if return_fixture:
        source = add_return_fixture(source)
        receivers += 5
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
        "experiment": "return-fixture" if return_fixture else "baseline",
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
    p.add_argument("--return-fixture", action="store_true", help="Isolated second emissive fixture experiment")
    args = p.parse_args()
    prepare(args.out, args.profile, args.return_fixture)
