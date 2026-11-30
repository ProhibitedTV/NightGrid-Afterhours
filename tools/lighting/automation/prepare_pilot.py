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


EXPERIMENTS = {"baseline": {}, "probe16": {"generate_probes_subdiv": 3},
               "bounce6": {"bounces": 6},
               "return-fixture": {"fixture_center_m": [6.55, 3.294, 8.55], "additional_receivers": 5}}


def experimental_source(source, profile, experiment):
    settings = EXPERIMENTS[experiment]
    if experiment == "baseline":
        return source
    if profile != "synaxis-ground":
        raise ValueError("Experiments are ground-floor only")
    if experiment == "return-fixture":
        return add_return_fixture(source)
    lines = source.splitlines(keepends=True)
    matches = [i for i, line in enumerate(lines) if line.startswith('[node name="Indirect" type="LightmapGI"')]
    if len(matches) != 1:
        raise ValueError("Expected exactly one ground-floor LightmapGI")
    i = matches[0] + 1
    end = next((j for j in range(i, len(lines)) if lines[j].startswith("[")), len(lines))
    for key, value in settings.items():
        if any(line.startswith(key + " = ") for line in lines[i:end]):
            raise ValueError("Ground-floor experiment baseline changed: " + key)
    lines[i:i] = [f"{key} = {value}\n" for key, value in settings.items()]
    return "".join(lines)


def validate_glazed_candidate(candidate):
    """Validate the generated geometry datum and content hash."""
    candidate = candidate.resolve()
    root = ROOT.resolve()
    if candidate == root or root in candidate.parents or candidate in root.parents:
        raise ValueError("Glazing candidate must be outside checkout")
    manifest = candidate / "frontage_layout.json"
    model = candidate / "ground_envelope_glazed_candidate.glb"
    if not manifest.is_file() or not model.is_file() or model.is_symlink() or manifest.is_symlink():
        raise ValueError("Missing generated glazing candidate")
    data = json.loads(manifest.read_text(encoding="utf-8"))
    if data.get("mode") != "candidate-not-production" or data.get("requires_rebake") is not True:
        raise ValueError("Not a scratch glazing candidate")
    import sys
    sys.path.insert(0,str(ROOT/"tools/asset_refinement"))
    from synaxis_frontage_layout import front_wall_boxes, window_boxes
    expected = json.loads(json.dumps({"opaque_front_wall_boxes":front_wall_boxes(True),
                                     "transparent_pane_boxes":window_boxes()}))
    for key, value in expected.items():
        if data.get(key) != value:
            raise ValueError("Glazing datum mismatch: "+key)
    digest = hashlib.sha256(model.read_bytes()).hexdigest()
    if data.get("shell_sha256") != digest:
        raise ValueError("Candidate shell hash mismatch")
    return model, digest

def prepare(out, profile="reception", return_fixture=False, experiment="baseline", glazed_candidate=None):
    # Retain the existing Python and command-line return-fixture interface.
    if return_fixture:
        if experiment not in ("baseline", "return-fixture"):
            raise ValueError("Choose only one experiment")
        experiment = "return-fixture"
    out=out.resolve()
    if out==ROOT or ROOT in out.parents or out in ROOT.parents or out.exists():
        raise ValueError("Use a new scratch directory outside checkout")
    candidate_model = None
    candidate_hash = None
    if glazed_candidate is not None:
        if profile != "synaxis-ground" or experiment != "baseline":
            raise ValueError("Glazed shell must be a separate ground-floor baseline trial")
        candidate_model, candidate_hash = validate_glazed_candidate(glazed_candidate)
    scene_path, node_path, receivers, probes = PROFILES[profile]
    source=(ROOT/scene_path).read_text(encoding="utf-8")
    paths=re.findall(r'path="res://([^"]+)"',source)
    if not paths or not any(x.endswith(".lmbake") for x in paths):
        raise ValueError("Pilot scene dependencies changed")
    source=re.sub(r'^\[ext_resource type="LightmapGIData"[^\n]*\]\n','',source,flags=re.M)
    source=re.sub(r'^light_data = ExtResource\("[^"]+"\)\n','',source,flags=re.M)
    source = experimental_source(source, profile, experiment)
    receivers += EXPERIMENTS[experiment].get("additional_receivers", 0)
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
    if candidate_model is not None:
        # Use a distinct resource identity and regenerate lightmap UV imports.
        original = "assets/models/nightgrid/synaxis_architecture/ground_envelope.glb"
        candidate_relative = "assets/models/nightgrid/synaxis_architecture/ground_envelope_glazed_candidate.glb"
        matches = [line for line in source.splitlines() if 'path="res://'+original+'"' in line]
        if len(matches) != 1:
            raise ValueError("Expected exactly one production shell dependency")
        line = matches[0]
        source = source.replace(line,re.sub(r' uid="[^"]+"','',line.replace(original,candidate_relative)))
        dest = out/candidate_relative
        shutil.copy2(candidate_model,dest)
        import_text = (ROOT/(original+".import")).read_text(encoding="utf-8")
        import_text = re.sub(r'^uid=.*\n','',import_text,flags=re.M)
        import_text = re.sub(r'^path=.*\n','',import_text,flags=re.M)
        import_text = re.sub(r'^source_file=.*\n','source_file="res://'+candidate_relative+'"\n',import_text,flags=re.M)
        import_text = re.sub(r'^dest_files=.*\n','',import_text,flags=re.M)
        (out/(candidate_relative+".import")).write_text(import_text,encoding="utf-8")
        hashes[candidate_relative] = candidate_hash
    scene=out/scene_path; scene.parent.mkdir(parents=True,exist_ok=True)
    scene.write_text(source,encoding="utf-8")
    if candidate_model is not None:
        from synaxis_frontage_layout import preview_scene
        preview = out/"scenes/synaxis/glazed_frontage_preview.tscn"
        preview.write_text(preview_scene(),encoding="utf-8")
        hashes[str(preview.relative_to(out))] = hashlib.sha256(preview.read_bytes()).hexdigest()
    plugin=out/"addons/nightgrid_bake"; plugin.mkdir(parents=True)
    shutil.copy2(Path(__file__).with_name("pilot_plugin.gd.txt"),plugin/"pilot_plugin.gd")
    (plugin/"plugin.cfg").write_text('[plugin]\nname="NightGrid Bake Pilot"\ndescription="Isolated editor lightmap automation"\nauthor="BitRiver"\nversion="1.0"\nscript="pilot_plugin.gd"\n',encoding="utf-8")
    (out/"project.godot").write_text('config_version=5\n[application]\nconfig/name="NightGrid Isolated Bake Pilot"\n[editor_plugins]\nenabled=PackedStringArray("res://addons/nightgrid_bake/plugin.cfg")\n[rendering]\nrenderer/rendering_method="forward_plus"\n',encoding="utf-8")
    (out/"nightgrid_bake_pilot.marker").write_text("isolated candidate\n",encoding="utf-8")
    (out/"inputs.json").write_text(json.dumps({
        "profile": profile, "scene": scene_path, "gi_node": node_path,
        "experiment": experiment, "experiment_settings": EXPERIMENTS[experiment],
        "receivers": receivers, "probes": probes,
        "glazed_candidate_shell_sha256": candidate_hash,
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
    p.add_argument("--experiment", choices=EXPERIMENTS, default="baseline")
    p.add_argument("--glazed-candidate",type=Path,help="Generated scratch glazing directory; opaque-shell bake trial only")
    args = p.parse_args()
    prepare(args.out, args.profile, args.return_fixture, args.experiment,args.glazed_candidate)
