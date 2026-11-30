"""Isolate actual staff-core review geometry; never enable a bake plugin."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil

ROOT=Path(__file__).resolve().parents[3]
VALIDATOR="tools/lighting/validate_synaxis_staff_core_candidate.gd"

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def stage(source, out, survey):
    source,out,survey=source.resolve(),out.resolve(),survey.resolve()
    if out.exists() or any(out==p or p in out.parents or out in p.parents for p in (ROOT,source)):
        raise ValueError("Use fresh isolated review destination")
    inv=json.loads((source/"staff_core_inventory.json").read_text())
    if inv["status"]!="unbaked-stair-core-review-only" or inv["native_bake_approved"] is not False or inv["source_survey_sha256"]!=sha(survey):
        raise ValueError("Unmatched survey or review inventory")
    for name,digest in inv["source_hashes"].items():
        p=ROOT/name
        if not name.startswith("scripts/synaxis_") or ROOT not in p.resolve().parents or sha(p)!=digest:
            raise ValueError("Changed source "+name)
    out.mkdir(parents=True)
    hashes={}
    def copy(src,name):
        dst=out/name
        dst.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(src,dst)
        hashes[name]=sha(dst)
    body=(source/"staff_core.tscn").read_text(encoding="utf-8")
    for name in sorted(set(re.findall(r'path="res://([^"]+)"',body))):
        p=ROOT/name
        if not name.startswith("assets/") or "::" in name or ROOT not in p.resolve().parents or not p.is_file():
            raise ValueError("Unexpected external dependency "+name)
        copy(p,name)
        if (ROOT/(name+".import")).is_file():
            copy(ROOT/(name+".import"),name+".import")
    body=re.sub(r'^(\[ext_resource[^\n]*?) uid="[^"]+"',r'\1',body,flags=re.M)
    (out/"staff_core.tscn").write_text(body,encoding="utf-8")
    hashes["staff_core.tscn"]=sha(out/"staff_core.tscn")
    copy(source/"staff_core_inventory.json","staff_core_inventory.json")
    copy(survey,"source_survey.json")
    copy(ROOT/VALIDATOR,VALIDATOR)
    (out/"project.godot").write_text('config_version=5\n[application]\nconfig/name="NightGrid Staff Core Review"\n[editor_plugins]\nenabled=PackedStringArray()\n[rendering]\nrenderer/rendering_method="forward_plus"\n',encoding="utf-8")
    hashes["project.godot"]=sha(out/"project.godot")
    (out/"review_inputs.json").write_text(json.dumps({"status":"review-only","dependencies":hashes,"receivers":len(inv["receivers"]),"probes":len(inv["probes"])},indent=2)+"\n")
    print("STAFF_CORE_REVIEW STAGED",out)

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    for key in ("source","out","survey"):
        p.add_argument("--"+key,type=Path,required=True)
    a=p.parse_args()
    stage(a.source,a.out,a.survey)
